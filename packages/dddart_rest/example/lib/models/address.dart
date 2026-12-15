import 'package:dddart/dddart.dart';

/// An address has no separate ID in this model. Two addresses compare equal
/// when all fields in `props` match. To move a user, replace the whole value.
class Address extends Value {
  /// Creates an Address with the specified properties
  ///
  /// In a production system, this constructor would validate:
  /// - street is not empty
  /// - city is not empty
  /// - state matches valid state codes
  /// - zipCode matches the country's postal code format
  /// - country is a valid country code or name
  const Address({
    required this.street,
    required this.city,
    required this.state,
    required this.zipCode,
    required this.country,
  });

  /// Street address (e.g., "123 Main St", "456 Oak Ave Apt 2B")
  final String street;

  /// City name (e.g., "Springfield", "Portland")
  final String city;

  /// State or province code (e.g., "IL", "OR", "ON")
  final String state;

  /// Postal/ZIP code (e.g., "62701", "97201", "M5H 2N2")
  final String zipCode;

  /// Country name or code (e.g., "USA", "Canada", "United Kingdom")
  final String country;

  /// Defines which properties participate in equality comparison
  ///
  /// Two Address instances are equal if all these properties are equal.
  /// This is used by the Value base class to implement == and hashCode.
  @override
  List<Object?> get props => [street, city, state, zipCode, country];
}
