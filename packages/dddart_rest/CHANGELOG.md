> Historical record; it may describe retired APIs. For current usage, start at
> [the documentation index](../../docs/README.md).

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- Device-code saves use the shared persistence lifecycle to refresh `updatedAt`
  before storing the grant, matching the other built-in repositories.
- Explicit per-operation public, authenticated and custom access policies replace
  implicit authorization hooks. Typed caller/operation contexts support anonymous
  access and application-owned query scope on every collection path.
- Custom aggregate policies explicitly supply complete domain snapshots,
  independently of public response projections.
- Custom mutations bind stored-state permission to an atomic revision; POST is
  create-only and missing PUTs also evaluate create permission. Incapable custom
  mutation backends fail closed. Public CRUD remains supported.
- Added the executable public-leaderboard/private-documents/public-CRUD example
  and real HTTP caller/operation matrix. 1.0 is the first compatibility baseline;
  obsolete prerelease migration instructions were removed.

- Share typed credential verification through `CredentialVerifier` and
  `TokenAuthenticationHandler` across HTTP and native event authorization.
  Built-in JWT issuance/refresh and optional OAuth verification remain available;
  `JwtCredentialVerifier` works without a token repository or Shelf request.
- Add narrow `credentials.dart` and `http.dart` exports for standalone runtimes.

- POST validates the final aggregate's canonical REST key after preCreate and
  before authorization/persistence. Unsupported request identities return 400
  Problem Details without writes, matching the other CRUD routing constraints.
- **BREAKING:** CRUD resources, query callbacks and authorization handlers carry
  concrete identity types. Configure explicit key codecs for native/scoped IDs;
  routing URI-decodes one segment once and direct handlers accept canonical keys.
- Stock auth aggregates explicitly use UUID identities and own generated JSON
  parts. Invalid UUID path keys now follow the codec's DeserializationException
  path while retaining HTTP 400 behavior.

- **BREAKING:** `CrudResource<T, I, TClaims>` no longer enumerates repositories for
  unfiltered collection GETs. Configure `collectionHandler` to perform
  datastore-side selection, ordering, pagination, and total counting; without
  one, the request returns 400.
- **BREAKING:** Removed the repository-enumeration helpers (`getAllItems`,
  `findFirstItem`, and their legacy aliases).
- **BREAKING:** `JwtAuthHandler` now requires a
  `RefreshTokenRepository<TRefreshToken>` with `findByToken`. Refresh and revoke
  no longer enumerate stored tokens, and datastore failures are not relabeled
  as token misses.
- `InMemoryRefreshTokenRepository<T>` is the reference adapter for examples and
  tests.
- **BREAKING:** `CrudResource<T, I, TClaims>` now requires one `JsonSerializer<T>` through
  `serializer` instead of a content-type-to-serializer map.
- **BREAKING:** `ResponseBuilder<T>.ok`, `.created`, and `.okList` now accept a
  `JsonSerializer<T>` and no longer take a positional content-type argument.
- CRUD success bodies use `application/json`; collection bodies are valid JSON
  arrays and stock errors use `application/problem+json`.
- `Accept` values that do not allow JSON return 406, and `POST`/`PUT` requests
  without `Content-Type: application/json` return 415, before request side
  effects.
- `PUT` now rejects a deserialized aggregate whose ID differs from the route ID
  with a problem+json 400 response before authorization, ETag lookup, or
  persistence.
- `OAuthJwtAuthHandler` now rejects expired and not-yet-valid JWTs, with a
  configurable `clockSkewTolerance` that defaults to zero.
- **BREAKING:** `JwtAuthHandler` now requires an asynchronous `claimsLoader`
  keyed by validated user ID. It reloads authoritative application claims for
  initial issuance and refresh, and a `null` result refuses token issuance.
- **BREAKING:** `AuthEndpoints` no longer accepts `claimsBuilder`; claim loading
  belongs to `JwtAuthHandler`. Application claims are included only in access
  tokens, never in opaque refresh tokens.
- **BREAKING:** `JwtAuthHandler` now requires a typed
  `RefreshTokenLifecycle<TRefreshToken>`, and `AuthEndpoints` requires a typed
  `DeviceCodeLifecycle<TDeviceCode>`. Standard implementations support the base
  token types; custom lifecycles preserve custom runtime types and state through
  creation, transition, lookup, and typed persistence.
- Authentication persistence guidance no longer presents generated MongoDB CRUD
  repositories as production-ready authentication adapters. No verified MongoDB
  authentication adapter is currently shipped.
- **BREAKING:** `AuthEndpoints` now requires a `DeviceCodeRepository<T>`.
  Approved device grants are bound to the exact requesting client ID and are
  atomically consumed once; mismatched and subsequent redemptions return
  `invalid_grant`.
- `InMemoryDeviceCodeRepository<T>` provides the reference atomic repository for
  examples and tests. Production adapters must use a database conditional
  operation rather than an ordinary read followed by `save()`.

### Added

- **ETag-based conditional update checks** - Can detect a different current ETag before a PUT
  - `ETag` header automatically included in GET, POST, and PUT responses
  - `If-Match` header validation in PUT requests
  - `412 Precondition Failed` response when ETag mismatches
  - Two ETag strategies: `timestamp` (default) and `contentHash`
  - `ETagGenerator` class for generating and validating ETags
  - `ConcurrencyException` value type for describing ETag mismatches; ordinary
    repository saves do not throw it
  - Backward compatible - `If-Match` header is optional
  - The ETag comparison and repository save are separate operations; overlapping
    writes can both pass validation, so this is not atomic optimistic locking
  - Example: `example/etag_concurrency_example.dart`

## [0.9.0] - 2024-11-17

### Changed

**BREAKING: Package renamed from `dddart_http` to `dddart_rest`**

This package has been renamed to better reflect its purpose of providing RESTful CRUD APIs for DDD aggregate roots, distinguishing it from other HTTP concerns like webhook handling.

#### Migration Required

**1. Update pubspec.yaml:**
```yaml
dependencies:
  dddart_rest: ^0.9.0  # Changed from dddart_http
```

**2. Update imports:**
```dart
// Before
import 'package:dddart_http/dddart_http.dart';

// After
import 'package:dddart_rest/dddart_rest.dart';
```

**3. Update logger configuration (if used):**
```dart
// Before
Logger('dddart.http').level = Level.INFO;

// After
Logger('dddart.rest').level = Level.INFO;
```

#### What Changed
- Package name: `dddart_http` → `dddart_rest`
- Import path: `package:dddart_http/*` → `package:dddart_rest/*`
- Logger name: `dddart.http` → `dddart.rest`

#### What Stayed the Same
- All API surfaces remain identical
- No breaking changes to functionality
- All class names and methods unchanged

### Internal
- Removed circular dependency with `dddart_webhooks` package
- Removed `registerWebhook()` method from `HttpServer` (webhooks should use `WebhookResource` directly)

## [0.8.0] and earlier

See git history for changes prior to the rename.
