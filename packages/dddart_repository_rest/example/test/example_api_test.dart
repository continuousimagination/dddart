import 'package:dddart/dddart.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';
import 'package:dddart_repository_rest_example/example_api.dart';
import 'package:dddart_repository_rest_example/product.dart';
import 'package:dddart_repository_rest_example/user.dart';
import 'package:test/test.dart';

void main() {
  test(
    'the paired API rejects a malformed PUT and accepts the generated user',
    () => withExampleApi((baseUrl) async {
      final connection = RestConnection(baseUrl: baseUrl);
      try {
        final user =
            User(firstName: 'John', lastName: 'Doe', email: 'john@example.com');
        final uri = connection.identityUri('/users', user.id.uuid);
        final response = await connection.client.put(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: '{}',
        );
        expect(response.statusCode, 400);
        expect((await connection.client.get(uri)).statusCode, 404);

        final users = UserRestRepository(connection);
        await users.save(user);
        final restored = await users.getById(user.id);
        expect(restored.email, user.email);
        expect(restored.createdAt, user.createdAt);
        final item = await connection.client.get(uri);
        final tag = item.headers['etag']!;
        final repeat = await connection.client.get(
          uri,
          headers: {'If-None-Match': tag},
        );
        expect(repeat.statusCode, 200);
        expect(repeat.headers['etag'], tag);
        expect(repeat.body, item.body);
        await users.deleteById(user.id);
        expect((await connection.client.get(uri)).statusCode, 404);
      } finally {
        connection.dispose();
      }
    }),
  );

  test(
    'product queries encode one filter, page after sorting and reject invalid ranges',
    () => withExampleApi((baseUrl) async {
      final connection = RestConnection(baseUrl: baseUrl);
      try {
        final catalog = ProductRestRepository(connection);
        const category = 'Home & Office';
        for (final name in ['C', 'A', 'B']) {
          await catalog.save(Product(
              name: name, description: name, price: 5, category: category));
        }
        final page = await catalog.findByCategory(category, skip: 1, take: 1);
        expect(page.single.name, 'B');
        expect((await catalog.findByPriceRange(5, 5)).map((p) => p.name),
            ['A', 'B', 'C']);
        await expectLater(
          catalog.findByPriceRange(9, 2),
          throwsA(isA<RepositoryException>().having(
            (error) => error.type,
            'mapped status',
            RepositoryExceptionType.constraint,
          )),
        );
      } finally {
        connection.dispose();
      }
    }),
  );
}
