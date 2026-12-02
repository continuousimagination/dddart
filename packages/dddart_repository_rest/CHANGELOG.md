> Historical record; it may describe retired APIs. For current usage, start at
> [the documentation index](../../docs/README.md).

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- Generated saves refresh submitted aggregate-graph timestamps before HTTP
  serialization. Server-maintained values, including a server's own `updatedAt`,
  require a subsequent read; saves do not hydrate the caller's aggregate.

- Generated repositories accept an optional `eventPublisher` and await separate
  event publication after successful public aggregate CRUD. Failed publication
  leaves the event pending without failing an already successful save.

- **BREAKING:** Generated repositories implement Repository<T, I> with concrete
  IDs, optional identityCodecs injection and shared JSON codecs. Canonical keys
  are URI-encoded once; invalid keys fail before HTTP I/O. HTTP 400 maps to a
  constraint error and a mismatched response identity is rejected.
- Custom inherited repository methods are deduplicated with their resolved
  generic, named and default parameter signatures intact.

- Generated CRUD repositories now request JSON responses with
  `Accept: application/json`.
- Generated `save` requests explicitly send JSON bodies with
  `Content-Type: application/json`.

## [0.1.0] - 2025-12-02

### Added

- Initial release of dddart_repository_rest
- Code generation for REST API-backed repositories
- `@GenerateRestRepository` annotation for aggregate roots
- `RestConnection` class for managing HTTP client and authentication
- Integration with dddart_rest_client for automatic authentication
- Support for custom repository interfaces with domain-specific queries
- Comprehensive HTTP status code to RepositoryException mapping
- Generated repositories support CRUD operations (getById, save, deleteById)
- Automatic JSON serialization using dddart_json serializers
- Support for both authenticated and unauthenticated REST connections
