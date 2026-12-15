import 'package:dddart_repository_rest/dddart_repository_rest.dart';

import 'lib/example_api.dart';
import 'lib/product.dart';

Future<void> main() => withExampleApi((baseUrl) async {
      final connection = RestConnection(baseUrl: baseUrl);
      try {
        // ProductRestRepository extends the generated base in lib/product.dart.
        final catalog = ProductRestRepository(connection);
        final products = [
          Product(
              name: 'Laptop',
              description: 'Portable computer',
              price: 1299,
              category: 'Electronics'),
          Product(
              name: 'Desk Chair',
              description: 'Adjustable seat',
              price: 300,
              category: 'Home & Office'),
          Product(
              name: 'Desk Lamp',
              description: 'Reading light',
              price: 35,
              category: 'Home & Office'),
          Product(
              name: 'Keyboard',
              description: 'Mechanical keys',
              price: 50,
              category: 'Electronics'),
        ];
        for (final product in products) {
          await catalog.save(product);
        }

        final office = await catalog.findByCategory('Home & Office');
        final names = office.map((p) => p.name).join(', ');
        if (names != 'Desk Chair, Desk Lamp') {
          throw StateError('The category filter returned $names.');
        }
        print('Home & Office: $names');

        final affordable = await catalog.findByPriceRange(50, 300);
        final inRange = affordable.map((p) => p.name).join(', ');
        if (inRange != 'Desk Chair, Keyboard') {
          throw StateError('The inclusive range returned $inRange.');
        }
        print('From 50 through 300: $inRange');
        for (final product in products) {
          await catalog.deleteById(product.id);
        }
      } finally {
        connection.dispose();
      }
    });
