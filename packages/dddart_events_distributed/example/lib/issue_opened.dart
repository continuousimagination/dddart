// The generated serializer calls jsonEncode and jsonDecode in this library.
import 'dart:convert';

import 'package:dddart/dddart.dart';
import 'package:dddart_events_distributed/dddart_events_distributed.dart';
import 'package:dddart_json/dddart_json.dart';
import 'package:dddart_serialization/dddart_serialization.dart';

part 'issue_opened.g.dart';

/// The source system assigns case-sensitive IDs to issues and occurrences.
class RemoteId extends Identity {
  const RemoteId(this.value);
  final String value;

  @override
  List<Object?> get props => [value];
}

class RemoteIdCodec implements IdentityCodec<RemoteId> {
  const RemoteIdCodec();

  @override
  Object toJson(RemoteId id) => {'remote': id.value};

  @override
  RemoteId fromJson(Object? json) {
    if (json is! Map || json['remote'] is! String) {
      throw const FormatException('Expected a remote identity');
    }
    return RemoteId(json['remote'] as String);
  }

  @override
  String toKey(RemoteId identity) => identity.value;

  @override
  RemoteId fromKey(String key) => RemoteId(key);
}

@Serializable()
@DistributedEvent('issue.opened.v1')
class IssueOpened extends DomainEvent<RemoteId, RemoteId> {
  IssueOpened({
    required super.aggregateId,
    required super.eventId,
    required this.title,
    DateTime? occurredAt,
    super.context,
  }) : super(occurredAt: (occurredAt ?? DateTime.now()).toUtc());

  final String title;
}
