import 'package:dddart/dddart.dart';

/// A Profile belongs to a User. The application always saves and reloads
/// the pair through the user repository. The profile keeps its own ID and
/// timestamps, so even identical biographies can belong to distinct profiles.
class Profile extends Entity<UuidValue> {
  /// Creates a Profile with the specified properties
  ///
  /// The id, createdAt, and updatedAt are inherited from Entity and managed
  /// by the framework. When creating a new Profile, these can be omitted and
  /// will be auto-generated. When deserializing from storage, they are provided.
  Profile({
    required this.bio,
    required this.avatarUrl,
    required this.phoneNumber,
    UuidValue? id,
    super.createdAt,
    super.updatedAt,
  }) : super(id: id ?? UuidValue.generate());

  /// User's biography or description
  /// In a production system, this might have length limits or formatting rules
  final String bio;

  /// URL to user's avatar image
  /// In a production system, this would be validated as a proper URL
  final String avatarUrl;

  /// User's phone number
  /// In a production system, this might be a PhoneNumber value object with validation
  final String phoneNumber;

  /// Creates a copy of this Profile with the specified fields replaced
  Profile copyWith({
    String? bio,
    String? avatarUrl,
    String? phoneNumber,
    UuidValue? id,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Profile(
      bio: bio ?? this.bio,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
