import 'dart:io' as io;

import 'package:dddart/dddart.dart';
import 'package:dddart_rest/dddart_rest.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

import 'product.dart';
import 'user.dart';

/// Start a fresh API with the same generated codecs as the client.
Future<void> withExampleApi(
  Future<void> Function(String baseUrl) run, {
  AuthenticationHandler<void>? verifier,
}) async {
  final listener = await shelf_io.serve(
    buildExampleApi(verifier: verifier),
    io.InternetAddress.loopbackIPv4,
    0,
  );
  try {
    await run('http://127.0.0.1:${listener.port}');
  } finally {
    await listener.close(force: true);
  }
}

/// User profiles and products live only for this run.
Handler buildExampleApi({AuthenticationHandler<void>? verifier}) {
  final users = UserJsonSerializer();
  final products = InMemoryRepository<Product, UuidValue>();
  final server = HttpServer()
    ..registerResource(
      CrudResource<User, UuidValue, void>(
        path: '/users',
        repository: InMemoryConditionalRepository<User, UuidValue>(
          clone: (user) => users.fromJson(users.toJson(user)),
        ),
        serializer: users,
        authenticationHandler: verifier,
      ),
    )
    ..registerResource(
      CrudResource<Product, UuidValue, void>(
        path: '/products',
        repository: products,
        serializer: ProductJsonSerializer(),
        authenticationHandler: verifier,
        queryHandlers: {
          'category': (_, filters, skip, take, __) async => _page(
                products
                    .getAllSync()
                    .where((p) => p.category == filters['category']),
                skip,
                take,
              ),
          'priceRange': (_, filters, skip, take, __) async {
            // CrudResource accepts a single filter plus skip and take.
            final limits = filters['priceRange']!.split(',');
            if (limits.length != 2) {
              throw const FormatException('Expected priceRange=min,max.');
            }
            final min = double.tryParse(limits.first);
            final max = double.tryParse(limits.last);
            if (min == null ||
                max == null ||
                !min.isFinite ||
                !max.isFinite ||
                min < 0 ||
                max < min) {
              throw const FormatException('Invalid price range.');
            }
            return _page(
              products
                  .getAllSync()
                  .where((p) => p.price >= min && p.price <= max),
              skip,
              take,
            );
          },
        },
      ),
    );
  return server.buildHandler();
}

// In a database, perform the filter, order, count and page selection there.
QueryResult<Product> _page(Iterable<Product> matches, int skip, int take) {
  final ordered = matches.toList()
    ..sort((a, b) {
      final byName = a.name.compareTo(b.name);
      return byName != 0 ? byName : a.id.uuid.compareTo(b.id.uuid);
    });
  return QueryResult(
    ordered.skip(skip).take(take).toList(),
    totalCount: ordered.length,
  );
}
