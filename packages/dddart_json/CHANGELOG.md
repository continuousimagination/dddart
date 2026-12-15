> Historical record; it may describe retired APIs. For current usage, start at
> [the documentation index](../../docs/README.md).

# Changelog

All notable changes to `dddart_json` will be documented in this file.

## [0.9.0] - Unreleased

### Added

- Generated serializers implement optional `PersistedEntityGraph<T>` enumeration
  for repository timestamp maintenance across persisted children. Enumeration
  does not mutate or serialize objects and preserves immutable event snapshots.
- Concrete `DomainEvent<I>` serializers preserve occurrence UUIDs, event time,
  aggregate identity codecs and context through named metadata parameters.
  Erased identity declarations fail generation. Inaccessible private ancestor
  state from another Dart library is not serialized.
- Concrete identity-aware generation, injected/shared `IdentityCodecRegistry`,
  native/scoped identity collections and canonical identity map keys. Resolve
  inherited generic state and reject erased/open identity declarations.
- Breaking migration: UUID consumers use `AggregateRoot<UuidValue>`/`Entity<UuidValue>`;
  regenerate serializers after adopting the typed core API.
- Initial prerelease of JSON serializer generation for dddart aggregate roots,
  entities, and values.

## Unreleased

- A same-library private field that cannot be passed as a public named
  argument now produces a generation diagnostic at the field. Use the
  [reservation mapping](../../docs/quickstarts/reservation/README.md)
  or a handwritten serializer.
- Breaking: generate serializers for both concrete identity types in DomainEvent<A, E>; preserve custom event IDs through inherited generic fields and reject erased identity types.
