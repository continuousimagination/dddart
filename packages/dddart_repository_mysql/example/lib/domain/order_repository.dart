import 'package:dddart/dddart.dart';
import 'package:dddart_repository_mysql_example/domain/order_with_custom_repo.dart';

/// Custom repository interface for Order with domain-specific query methods.
abstract class OrderRepository
    implements Repository<OrderWithCustomRepo, UuidValue> {
  /// Finds the newest orders for a customer, up to [limit].
  Future<List<OrderWithCustomRepo>> findByCustomerName(
    String customerName, {
    int limit = 20,
  });

  /// Finds the newest orders totaling at least [minAmount] in this USD shop.
  Future<List<OrderWithCustomRepo>> findByMinimumAmount(
    double minAmount, {
    int limit = 20,
  });
}
