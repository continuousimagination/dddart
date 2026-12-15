/// Build runner entrypoint for SQLite repository generation.
///
/// The build runner calls this factory. Application code uses the annotation
/// and runtime library shown in the [SQLite quickstart](https://github.com/continuousimagination/dddart/blob/main/docs/quickstarts/sqlite/README.md).
library;

export 'src/generators/sqlite_repository_generator.dart'
    show sqliteRepositoryBuilder;
