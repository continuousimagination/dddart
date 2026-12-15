import 'dart:convert';
import 'package:dddart/dddart.dart';
import 'package:dddart_serialization/dddart_serialization.dart';
import 'package:dddart_json/dddart_json.dart';

part 'money.g.dart';

/// Prices in currencies with two decimal places. Accept whole cents and
/// whole quantities only. Fractional cents must be resolved before entry.
@Serializable()
class Money extends Value {
  const Money({required this.cents, required this.currency});

  final int cents;
  final String currency;

  @override
  List<Object?> get props => [cents, currency];

  @override
  String toString() {
    final sign = cents < 0 ? '-' : '';
    final fraction = (cents.abs() % 100).toString().padLeft(2, '0');
    return '$sign${cents.abs() ~/ 100}.$fraction $currency';
  }

  Money.zero(String currency) : this(cents: 0, currency: currency);

  Money operator +(Money other) {
    if (currency != other.currency) {
      throw ArgumentError('Cannot add $currency and ${other.currency}');
    }
    return Money(cents: cents + other.cents, currency: currency);
  }

  Money operator *(int quantity) =>
      Money(cents: cents * quantity, currency: currency);

  bool get isPositive => cents > 0;
}
