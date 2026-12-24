# dddart examples

Start here to see an aggregate raise an event and a listener react in the same process.

From the root of a DDDart checkout, run the following with the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart/example
dart pub get
dart run events_example.dart
```

The first run prints a welcome for Sam and a membership in `book-club`.
All programs run locally and exit on their own. They need no credentials or
running services. The file logger displays and removes a temporary file.
The other programs use memory and console output.

Try `dart run conditional_writes.dart` for two reads of 0, a rejected +10
and a final value of 11. Then run `dart run error_handling_example.dart`.
Expect one logged failure, two items reserved and two orders audited.
The listener awaits the operation inside a `try` block. Stream
`onError` callbacks handle errors emitted by the stream.

Run `dart run event_publication.dart` to let a repository notify the local
bus. Expect `Two saves, one local notification.` A second scenario keeps
later and rejected events pending for retry. Run `dart test` in the same
directory for the [failure and delivery checks](test/event_publication_test.dart).
See [which approach to use](../DOMAIN_EVENTS_GUIDE.md#choose-an-event-bus-or-publisher).

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [conditional_writes.dart](conditional_writes.dart) | Local run | Handle a stale revision by reloading and reapplying an edit. |
| [error_handling_example.dart](error_handling_example.dart) | Local run | Handle a failure in an event listener. |
| [event_serialization_example.dart](event_serialization_example.dart) | Local run | Serialize and reconstruct a domain event by hand. |
| [events_example.dart](events_example.dart) | Local run | Raise an event and subscribe to its type. |
| [logging_console.dart](logging_console.dart) | Local run | See registration and repository activity in the console. |
| [logging_file.dart](logging_file.dart) | Local run | Read back a temporary log before automatic cleanup. |
| [logging_hierarchical.dart](logging_hierarchical.dart) | Local run | Verify the third scenario inherits SEVERE and the fourth silences the event bus. |
| [event_publication.dart](event_publication.dart) | Local run | Adapt a local event bus to a repository publisher. Keep rejected events pending and acknowledge a successful retry. |
