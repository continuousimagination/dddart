# Serialization contract

`dddart_serialization` owns `Serializable`, `SerializationConfig`, identity
codecs, and `Serializer<T, C extends Object>`. A format chooses its configuration
type `C`; it need not accept JSON options. `dddart_json` supplies
`JsonSerializer<T> implements Serializer<T, SerializationConfig>` and generated
serializers. All JSON map/string/constructor/static configuration parameters are
`SerializationConfig?`. Wrong types fail static analysis; dynamic invocations
fail Dart's parameter check with `TypeError` before serialization begins.

## Defaults and composition

The default is `FieldRename.none` and `includeNullFields: false`. For generated
serializers, the concrete class's annotation replaces those defaults, an explicit
constructor config replaces the annotation, and a per-call config replaces the
constructor config. These are **whole configurations**, not field-by-field merges.
An ancestor's annotation is not merged into a concrete class's annotation.
`null` means use the serializer's default; it does not reset to framework defaults.

Nested serializers receive the parent's effective config and the same
instance-local `IdentityCodecRegistry`. Config overrides never replace codecs.
UUID has a stock codec; register each other concrete identity kind explicitly.
Static `encode`/`decode` construct a fresh serializer with annotation defaults;
pass config and registry explicitly when needed. No global registry is used.

`toJson`/`fromJson` work with maps. `serialize`/`deserialize` work with strings.
Map encoding does not run a JSON encoder: a misbehaving codec can return a value
that only fails when the caller subsequently encodes the map. Codec outputs must
be JSON-compatible, and their keys must be reversible and collision-free.

## Persisted entity enumeration

Generated serializers also implement the optional `PersistedEntityGraph<T>`
capability. `persistedEntities(object)` enumerates the live entities represented
by serialized fields, including children reached through nullable fields,
collections and value objects. Repositories pass these entities to
`saveWithEvents(entities: ...)` so timestamps are refreshed before encoding the
stored state. Enumeration itself does not mutate or serialize objects.

The traversal tracks object identity, includes each instance once, and terminates
cycles; it does not make cyclic graphs JSON-serializable. Identity references are
leaves. Embedded aggregate objects are included because their complete state is
written into the containing document. Domain-event snapshots are excluded to
preserve their historical contents.

Handwritten serializers retain their existing `JsonSerializer` contract for
encoding and decoding. When a generated graph reaches a handwritten serializer,
that serializer must implement `PersistedEntityGraph` and enumerate the entities
it actually writes, or return an empty iterable if it writes no live entities.
Missing capability throws an explicit `UnsupportedError` during enumeration;
ordinary serialization remains available. A custom repository can instead
supply its own entity iterable. There is no automatic reflection over arbitrary
application objects or untyped fields.

## Error boundaries

| Failure | Result |
| --- | --- |
| Malformed JSON text | DeserializationException with FormatException cause and captured stack |
| Null or non-object JSON where an object is required | DeserializationException |
| Missing required field, wrong field type, malformed timestamp/UUID/codec input | DeserializationException at the field/codec boundary; cause and stack retained |
| Codec rejects encoding with FormatException | SerializationException with cause and stack |
| JSON encoder rejects output, including a cycle or unsupported object | SerializationException with JsonUnsupportedObjectError cause and stack |
| Existing SerializationException or DeserializationException | Same exception object is rethrown, with its original type, metadata and stack |
| Wrong configuration type | Compile-time error, or TypeError for dynamic invocation |
| Duplicate/invalid registry registration | ArgumentError at registration; missing codec remains a typed SerializationException |
| Unrelated application failure (for example StateError from a codec or constructor) | Propagates unchanged; it is not relabeled as malformed input |

A codec signals invalid input with `FormatException` or a typed serialization
exception. Type casts while decoding an input field are also normalized. Do not
use an arbitrary application exception as an input-validation signal.

Generated serializers and handwritten serializers use the same
`JsonSerializer.encodeValue` and `JsonSerializer.readValue` boundaries. Handwritten
serializers can extend `JsonSerializer<T>` to inherit string behavior, implement
map methods with these helpers, validate the object shape, and keep application
constructors outside field-reading closures. Implementing the interface directly
also means implementing its contract; a custom override can always violate a
Dart interface's behavioral promises.

Errors normalized by these boundaries expose `cause` and `stackTrace`; deliberate
validation errors need not have an underlying cause. These diagnostics are for
application logging. HTTP responses still apply their own error/redaction policy.

Try the [JSON quickstart](quickstarts/json/README.md) to round-trip a model
with a generated serializer.

## Rebuild private state

The generated part uses the imports of its owning library. Include
`dart:convert` and provide an unnamed constructor with public named
parameters matching the fields to restore. A private backing field such as
`_confirmed` cannot be passed as `confirmed` automatically. Use a public
storage representation with explicit mapping, as in the
[reservation walkthrough](quickstarts/reservation/README.md), or write a
serializer. Restore the original IDs, timestamps and decision without
running a command that raises new events.
