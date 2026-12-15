/// Annotation for generating REST API-backed repository implementations.
///
/// This annotation marks aggregate root classes for code generation of
/// repository implementations that communicate with REST APIs via HTTP.
///
/// ## Resource Path
///
/// The [resourcePath] parameter specifies the URL path segment for the
/// aggregate type. If omitted, the path is generated from the class name
/// by converting to kebab case and pluralizing (User → `/users`,
/// OrderItem → `/order-items`).
///
/// ## Custom Interfaces
///
/// The [implements] parameter allows you to specify a custom repository
/// interface. The generator produces a concrete class for CRUD alone.
/// Extra methods require a subclass of the generated abstract base.
class GenerateRestRepository {
  /// Creates a REST repository generation annotation.
  ///
  /// [resourcePath] - Optional REST API resource path (e.g., '/users').
  /// If null, generates from class name (User → `/users`).
  ///
  /// [implements] - Optional custom repository interface to implement.
  /// If provided with custom methods, generates abstract base class.
  /// If null or only has base methods, generates concrete class.
  const GenerateRestRepository({
    this.resourcePath,
    this.implements,
  });

  /// The REST API resource path (e.g., '/users', '/orders').
  ///
  /// If null, the path is generated from the class name by converting
  /// to lowercase and pluralizing. For example:
  /// - User → `/users`
  /// - OrderItem → `/order-items`
  final String? resourcePath;

  /// Optional custom repository interface to implement.
  ///
  /// If provided with methods beyond base `Repository<T, I>`, generates an
  /// abstract base class requiring custom method implementation.
  ///
  /// If null or only has base methods, generates a concrete repository
  /// class ready for direct use.
  final Type? implements;
}
