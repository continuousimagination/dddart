/// Example domain model for a Product aggregate.
library;

import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_repository_rest/dddart_repository_rest.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

part 'product.g.dart';

/// Custom repository interface with domain-specific query methods.
abstract interface class ProductRepository
    implements Repository<Product, UuidValue> {
  /// Reads one page of products by category, ordered by name and ID.
  Future<List<Product>> findByCategory(String category,
      {int skip = 0, int take = 20});

  /// Reads one page of products within an inclusive price range.
  Future<List<Product>> findByPriceRange(double minPrice, double maxPrice,
      {int skip = 0, int take = 20});
}

/// Product aggregate root representing a product in the system.
@Serializable()
@GenerateRestRepository(
  resourcePath: '/products',
  implements: ProductRepository,
)
class Product extends AggregateRoot<UuidValue> {
  /// Creates a new product.
  Product({
    required this.name,
    required this.description,
    required this.price,
    required this.category,
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  /// Product name.
  final String name;

  /// Product description.
  final String description;

  /// Product price.
  final double price;

  /// Product category.
  final String category;
}

/// Custom implementation of ProductRepository with domain-specific queries.
///
/// This class extends the generated ProductRestRepositoryBase and implements
/// the custom query methods defined in the ProductRepository interface.
///
/// Since this class shares the generated part's Dart library, it can use the
/// library-private connection, serializer, path, and error-mapping helpers.
class ProductRestRepository extends ProductRestRepositoryBase {
  /// Creates a custom product repository.
  ProductRestRepository(super.connection);

  @override
  Future<List<Product>> findByCategory(String category,
          {int skip = 0, int take = 20}) =>
      _page('category', category, skip, take);

  @override
  Future<List<Product>> findByPriceRange(double minPrice, double maxPrice,
          {int skip = 0, int take = 20}) =>
      _page('priceRange', '$minPrice,$maxPrice', skip, take);

  Future<List<Product>> _page(
      String filter, String value, int skip, int take) async {
    // Encode the whole value. Spaces and '&' in a category remain data.
    final uri = Uri.parse('${_connection.baseUrl}$_resourcePath').replace(
      queryParameters: {filter: value, 'skip': '$skip', 'take': '$take'},
    );
    final response = await _connection.executeRequest(
      () =>
          _connection.client.get(uri, headers: {'Accept': 'application/json'}),
      operation: 'find products by $filter',
    );
    if (response.statusCode != 200) {
      throw _mapHttpException(response.statusCode, response.body);
    }
    final rows = jsonDecode(response.body) as List;
    return rows.map((row) => _serializer.fromJson(row)).toList();
  }
}
