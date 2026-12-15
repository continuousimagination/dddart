part of 'order_with_custom_repo.dart';

/// The generated base handles CRUD and provides the row and identity codecs.
class OrderWithCustomRepoMysqlRepository
    extends OrderWithCustomRepoMysqlRepositoryBase {
  OrderWithCustomRepoMysqlRepository(super.connection);

  @override
  Future<List<OrderWithCustomRepo>> findByCustomerName(
    String customerName, {
    int limit = 20,
  }) =>
      _readPage('o.customerName = ?', customerName, limit);

  @override
  Future<List<OrderWithCustomRepo>> findByMinimumAmount(
    double minAmount, {
    int limit = 20,
  }) =>
      // All items in this shop are priced in USD. An empty order totals zero.
      _readPage(
        '''COALESCE((
          SELECT SUM(i.quantity * i.unitPrice_amount)
          FROM order_item AS i WHERE i.orders_id = o.id
        ), 0) >= ?''',
        minAmount,
        limit,
      );

  // Only the two SQL expressions above supply the predicate. Bind caller input.
  Future<List<OrderWithCustomRepo>> _readPage(
    String predicate,
    Object value,
    int limit,
  ) async {
    RangeError.checkValueInInterval(limit, 1, 100, 'limit');
    return _connection.transaction(() async {
      final rows = await _connection.query(
        'SELECT o.* FROM $tableName AS o WHERE $predicate '
        'ORDER BY o.createdAt DESC, o.id LIMIT ?',
        [value, limit],
      );
      if (rows.isEmpty) return <OrderWithCustomRepo>[];

      // Limit orders first, then load their complete item lists in one query.
      final orders = rows.map((row) => _rowToJson(row)).toList();
      final itemsById = <String, List<Map<String, dynamic>>>{
        for (final order in orders) order['id'] as String: [],
      };
      final keys =
          itemsById.keys.map((id) => _encodeIdentity(UuidValue.fromString(id)));
      final placeholders = List.filled(keys.length, '?').join(', ');
      final items = await _connection.query(
        'SELECT * FROM order_item WHERE orders_id IN ($placeholders) '
        'ORDER BY orders_id, _list_position',
        keys.toList(),
      );
      for (final row in items) {
        final item = _rowToJson(row, 'OrderItem');
        final orderId = item.remove('orders_id') as String;
        item.remove('_list_position');
        itemsById[orderId]!.add(item);
      }
      return [
        for (final order in orders)
          _serializer.fromJson({...order, 'items': itemsById[order['id']]}),
      ];
    });
  }
}
