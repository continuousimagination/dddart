/// Marker available to authors of SQL adapters.
///
/// The supplied adapters each have their own builder and annotation.
/// Use `@GenerateSqliteRepository()` or `@GenerateMysqlRepository()`
/// on an application aggregate. This marker alone runs no builder.
class GenerateSqlRepository {
  /// Creates a SQL repository generation annotation.
  const GenerateSqlRepository();
}
