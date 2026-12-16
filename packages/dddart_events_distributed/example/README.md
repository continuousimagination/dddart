# dddart_events_distributed examples

Use native Dart in a [DDDart checkout](../../../docs/QUICKSTARTS.md#get-the-checkout). Start with
HTTP polling. The example creates an in-memory server on a temporary loopback
port and supplies local credentials. No AWS account or database is needed.

From the checkout root, use the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_events_distributed/example
dart pub get
dart run http_polling.dart
```

The program receives one change and saves its checkpoint. It closes the watch,
publishes two more changes, then listens immediately on the resumed watch.
The client and server close when the example finishes.

```text
HTTP polling accepted and delivered counter value 1.
Resumed from the checkpoint and recovered values 2 and 3.
```

## Generate JSON and an event registry

Stay in the same example directory. Build runner writes the generated Dart
parts under `lib/`. Run it again after changing a model.

```sh
dart run build_runner build --delete-conflicting-outputs
dart run generated_registry.dart
dart run custom_stored_event_json_example.dart
```

## Choose a program

| Program | How it runs | What to look for |
| --- | --- | --- |
| [http_polling.dart](http_polling.dart) | Loopback HTTP with a handwritten registry | Values 2 and 3 arrive during recovery. See [watch and resume](../../../docs/DISTRIBUTED_EVENTS.md#watch-and-resume) for checkpoint limits. |
| [generated_registry.dart](generated_registry.dart) | In memory after generation | Prints `issue.opened.v1: Update the guide`. A separate consumer registry restores the [event and custom identities](lib/issue_opened.dart). |
| [custom_stored_event_json_example.dart](custom_stored_event_json_example.dart) | In memory after generation | Prints `CustomStoredEvent JSON round-trip passed.` for a [custom record](lib/custom_stored_event.dart). |

All programs exit on their own and fail if a check fails. After generation,
run `dart test` here to check replay, timestamps and the failure when an
identity codec is missing.
