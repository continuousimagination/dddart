import 'dart:convert';

import 'package:dddart/dddart.dart' show Entity, Identity;
import 'package:dddart_serialization/dddart_serialization.dart';

/// Optional enumeration of the live entities written by a serializer.
///
/// Generated serializers implement this capability without changing timestamps.
/// Repositories pass the result to `saveWithEvents` at the persistence boundary.
/// Entity instances are visited by object identity, so shared instances appear
/// once even when reachable through several fields. Identity references and
/// immutable domain-event snapshots are not traversed. Embedded aggregate objects
/// are included because their complete state is serialized into the stored graph.
///
/// Handwritten serializers may implement this capability to enumerate their
/// persisted children explicitly. Merely implementing [JsonSerializer] does not
/// give a repository enough information to discover an application's object graph.
// This optional capability is distinct from the serialization contract.
// ignore: one_member_abstracts
abstract interface class PersistedEntityGraph<T> {
  /// Requests enumeration without imposing this capability on JSON serializers.
  ///
  /// A handwritten nested serializer must describe the entities it writes before
  /// a repository can maintain all their timestamps. Fail explicitly if that
  /// information is absent; ordinary JSON encoding and decoding remain usable.
  static Iterable<Entity<Identity>> enumerate<T>(
    JsonSerializer<T> serializer,
    T object, {
    Set<Object>? visited,
  }) {
    if (serializer is PersistedEntityGraph<T>) {
      return (serializer as PersistedEntityGraph<T>)
          .persistedEntities(object, visited: visited);
    }
    throw UnsupportedError(
      '${serializer.runtimeType} must implement PersistedEntityGraph<$T> '
      'to enumerate its persisted entities for repository timestamp maintenance.',
    );
  }

  /// Enumerates persisted entities, sharing [visited] during nested traversal.
  ///
  /// Omit [visited] at the outermost call. An implementation must create an
  /// identity-based set when it is omitted and pass the same set to children.
  Iterable<Entity<Identity>> persistedEntities(
    T object, {
    Set<Object>? visited,
  });
}

/// JSON serializers with typed configuration and shared error boundaries.
///
/// Extend this class for handwritten serializers. Implement [toJson] and
/// [fromJson], using [encodeValue] around encoding and [readValue] around field
/// decoding. Keep application constructors outside field decoding closures so
/// their programming errors remain visible. Generated serializers follow the
/// same contract. See docs/SERIALIZATION.md in the repository.
abstract class JsonSerializer<T> implements Serializer<T, SerializationConfig> {
  /// Converts to a JSON-compatible map using the default or per-call config.
  Map<String, dynamic> toJson(T object, [SerializationConfig? config]);

  /// Decodes an object map; invalid shape/fields throw DeserializationException.
  T fromJson(dynamic json, [SerializationConfig? config]);

  @override
  String serialize(T object, [SerializationConfig? config]) => encodeValue(
        () => jsonEncode(toJson(object, config)),
        expectedType: '$T',
      );

  @override
  T deserialize(String data, [SerializationConfig? config]) {
    final json = readValue(
      () => jsonDecode(data),
      expectedType: '$T',
      message: 'Failed to deserialize JSON',
    );
    if (json is! Map<String, dynamic>) {
      throw DeserializationException(
        'Expected JSON object but got ${json.runtimeType}',
        expectedType: '$T',
      );
    }
    return fromJson(json, config);
  }

  /// Normalizes explicit codec validation and unencodable JSON output.
  ///
  /// Existing typed exceptions and unrelated application errors pass through.
  /// Map encoders and generated/string serializers share this boundary.
  static R encodeValue<R>(R Function() encode, {String? expectedType}) {
    try {
      return encode();
    } on FormatException catch (error, stack) {
      throw SerializationException(
        'Invalid value for JSON serialization: $error',
        expectedType: expectedType,
        cause: error,
        stackTrace: stack,
      );
      // The JSON encoder represents unsupported input as an Error.
      // ignore: avoid_catching_errors
    } on JsonUnsupportedObjectError catch (error, stack) {
      throw SerializationException(
        'Value cannot be encoded as JSON: $error',
        expectedType: expectedType,
        cause: error,
        stackTrace: stack,
      );
    }
  }

  /// Decodes a declared enum name with an explicit input-validation failure.
  static E readEnum<E extends Enum>(Iterable<E> values, Object? input) {
    for (final value in values) {
      if (value.name == input) return value;
    }
    throw FormatException('Unknown enum value', input);
  }

  /// Decodes one input value, preserving typed errors and their identity.
  ///
  /// FormatException and TypeError at this boundary indicate malformed input.
  /// Do not place arbitrary application work inside [read]; other errors and
  /// exceptions are deliberately not relabeled as invalid input.
  static R readValue<R>(
    R Function() read, {
    String? expectedType,
    String? field,
    String message = 'Failed to deserialize',
  }) {
    try {
      return read();
    } on FormatException catch (error, stack) {
      throw DeserializationException(
        '$message: $error',
        expectedType: expectedType,
        field: field,
        cause: error,
        stackTrace: stack,
      );
      // A field cast is an input-shape check at this explicit boundary.
      // ignore: avoid_catching_errors
    } on TypeError catch (error, stack) {
      throw DeserializationException(
        '$message: $error',
        expectedType: expectedType,
        field: field,
        cause: error,
        stackTrace: stack,
      );
    }
  }
}
