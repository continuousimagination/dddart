import 'package:dddart/dddart.dart';
import 'package:dddart_json_example/domain/address.dart';
import 'package:dddart_json_example/domain/money.dart';
import 'package:dddart_json_example/domain/order.dart';
import 'package:dddart_json_example/domain/order_item.dart';
import 'package:dddart_json_example/domain/product_info.dart';
import 'package:test/test.dart';

void main() {
  const item = OrderItem(
    product: ProductInfo(name: 'Card', sku: 'A', category: 'Stationery'),
    quantity: 3,
    unitPrice: Money(cents: 10, currency: 'USD'),
  );

  test('a price is stored as whole cents, with no cross-currency addition', () {
    final codec = MoneyJsonSerializer();
    final json = codec.toJson(item.totalPrice);
    expect(json['cents'], 30);
    expect(codec.fromJson(json).toString(), '0.30 USD');
    expect(() => item.totalPrice + Money.zero('EUR'), throwsArgumentError);
  });

  test('an edit preserves write time and removes one matching line', () async {
    final created = DateTime.utc(2000);
    final order = Order(
      customerId: UuidValue.generate(),
      createdAt: created,
      updatedAt: created,
      shippingAddress: const Address(
        street: '1 Main St',
        city: 'Portland',
        state: 'OR',
        zipCode: '97201',
        country: 'USA',
      ),
      items: [item, item],
      status: OrderStatus.pending,
    );
    final edited = order.removeItem(item).withStatus(OrderStatus.confirmed);
    expect(edited.id, order.id);
    expect(edited.updatedAt, created);
    expect(order.items, hasLength(2));
    expect(edited.items.single, item);
    await InMemoryRepository<Order, UuidValue>().save(edited);
    expect(edited.updatedAt.isAfter(created), isTrue);
    final serializer = OrderJsonSerializer();
    final loaded = serializer.deserialize(serializer.serialize(edited));
    expect(loaded.createdAt, created);
    expect(loaded.status, OrderStatus.confirmed);
    expect(loaded.total.cents, 30);
    expect(loaded.items.single, item);
  });
}
