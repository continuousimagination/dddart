# dddart_repository_rest

Generated HTTP repositories sharing the typed DDDart aggregate contract.

[Capability boundaries](../../docs/CAPABILITIES.md) · [Supported imports](../../docs/PUBLIC_API.md)

## Get started

Run the [HTTP quickstart](../../docs/quickstarts/rest/README.md) in a new
application, or [run four paired clients and servers](example/README.md)
from a checkout. All four programs use a temporary loopback listener.

## Model and connection

Annotate a complete aggregate with `@Serializable()` and
`@GenerateRestRepository(resourcePath: ...)`, and declare its owning generated
part. The quickstart supplies all imports, builders and setup. IDs use explicit
JSON/key codecs, and the transport URI-escapes canonical keys as one path segment.

[RestConnection](lib/src/connection/rest_connection.dart) accepts a base URL and
optional auth provider or HTTP client. Omit a trailing slash from `baseUrl`
and start `resourcePath` with a slash. Public endpoints work without authentication.
Share the connection across repositories and dispose its resources when finished.
The [REST client guide](../dddart_rest_client/README.md) documents provider and
credential-storage behavior.

## Reads and updates

The [server fixture](example/lib/example_api.dart) and client use the same
generated JSON codecs. Use the same ID and wire fields on both ends. Ordinary
`save` sends PUT to an item. Repeating it updates the same record.
`saveConditional` with `ExpectedRevision.absent()` asks for create-only behavior.

For collection reads, add application methods to a custom interface and
implement them in a subclass in the library that owns the generated part.
The [product repository](example/lib/product.dart) uses `Uri.replace` with
`queryParameters` so `Home & Office` stays one value. Pass a single filter
plus `skip` and `take`. Each method returns one page ordered by name and ID.

Save methods refresh the submitted aggregate graph's `updatedAt` values before
serializing the HTTP request. The server may assign its own persisted values,
including another `updatedAt`. `save` returns `void`, and `saveConditional`
returns the server revision; neither copies response fields into the caller's
aggregate. Read it back with `getById`, or `getVersioned` when you also need its
revision, to obtain authoritative server-maintained values after a save.

Versioned reads and conditional operations use strong server ETags and HTTP
preconditions. The server must implement the matching atomic capability;
generation cannot create concurrency guarantees in a plain CRUD backend.
A 412 becomes `RevisionConflictException`. Reload and decide whether to
reapply the change. A versioned read without a usable tag or an unsupported
conditional write (501) raises `ConditionalCapabilityUnsupportedException`.
A lost write acknowledgment or a successful conditional save without a
usable new revision raises `ConditionalWriteUncertainException`. Check the
stored state before retrying. See the [request table](../dddart_rest/README.md#conditional-requests)
and [storage guarantees](../../docs/CONDITIONAL_WRITES.md).

Error translation maps HTTP failures to repository exceptions. Authentication is
optional and separate from storage preconditions. Browser use also requires
[CORS configuration](../dddart_rest/README.md#client-platforms) and
platform-specific callback and credential storage choices.

For custom query routes and a client with credentials, see the [package examples](example/README.md).
