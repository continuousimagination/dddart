import 'dart:convert';
import 'package:dddart/dddart.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:dddart_json/dddart_json.dart';
import 'money.dart';
import 'product_info.dart';

part 'order_item.g.dart';

/// Value object representing an item within an order.
///
/// Lines with the same product, quantity and unit price are interchangeable
/// here. Give lines their own IDs if customers can track or return two
/// otherwise identical lines independently.
@Serializable()
class OrderItem extends Value {
  const OrderItem({
    required this.product,
    required this.quantity,
    required this.unitPrice,
  });

  final ProductInfo product;
  final int quantity;
  final Money unitPrice;

  @override
  List<Object?> get props => [product, quantity, unitPrice];

  /// Calculate the total price for this line item
  Money get totalPrice => unitPrice * quantity;

  /// Check if this is a valid order item
  bool get isValid => quantity > 0 && unitPrice.isPositive;

  /// Get a description of this order item
  String get description =>
      '${product.name} x $quantity @ ${unitPrice.toString()}';

  @override
  String toString() =>
      'OrderItem(${product.sku}, qty: $quantity, price: $unitPrice)';

  /// Create a copy with updated quantity
  OrderItem withQuantity(int newQuantity) {
    return OrderItem(
      product: product,
      quantity: newQuantity,
      unitPrice: unitPrice,
    );
  }

  /// Create a copy with updated price
  OrderItem withPrice(Money newPrice) {
    return OrderItem(
      product: product,
      quantity: quantity,
      unitPrice: newPrice,
    );
  }
}
