import 'package:dddart/dddart.dart';
import 'address.dart';
import 'profile.dart';

/// The User owns its address and optional profile. Save the user as a unit.
/// An address is identified by its values. A profile keeps its own ID even
/// when a user changes their bio.
class User extends AggregateRoot<UuidValue> {
  /// New users get a UUID. The serializer supplies the saved ID and timestamps
  /// when reconstructing an existing user.
  User({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.address,
    this.profile,
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  final String firstName;
  final String lastName;
  final String email;
  final Address address;
  final Profile? profile;

  /// Creates a copy of this User with the specified fields replaced
  User copyWith({
    String? firstName,
    String? lastName,
    String? email,
    Address? address,
    Profile? profile,
    UuidValue? id,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return User(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      address: address ?? this.address,
      profile: profile ?? this.profile,
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
