# dddart_events_dynamodb examples

Use native Dart in a [DDDart checkout](../../../docs/QUICKSTARTS.md#get-the-checkout). Start
[DynamoDB Local](../../../docs/quickstarts/dynamodb/README.md#start-dynamodb-local)
on localhost port 8000 and wait for it to be ready. No AWS account is needed.

From the checkout root, use the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_events_dynamodb/example
dart pub get
dart run history.dart
```

| Program | How it runs | What to look for |
| --- | --- | --- |
| [history.dart](history.dart) | Creates a unique local table and deletes it in cleanup | Restores a typed event after a checkpoint, checks its message and occurrence metadata, then rotates the channel. |

Expect `Recovered "Draft ready" and rotated the note channel.` The program closes
the connection and exits. If you started the disposable container using the
linked instructions, stop it with `docker stop dddart-quickstart-dynamo`.
