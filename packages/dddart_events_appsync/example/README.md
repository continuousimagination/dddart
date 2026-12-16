# dddart_events_appsync examples

Use native Dart in a [DDDart checkout](../../../docs/QUICKSTARTS.md#get-the-checkout). Try the
authorizer and subscription handler locally with a test identity. No credentials,
network service or cloud account are needed after dependency resolution.

From the checkout root, use the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_events_appsync/example
dart pub get
dart run native_invocation.dart
```

Expect `Native authorizer and subscription contracts passed locally.` The
process exits without deploying anything. You can also check the integration
entrypoints locally. Compilation writes two kernel files under `.dart_tool/`.
The tests check event timestamps across time zones.

```sh
dart compile kernel lambda.dart -o .dart_tool/lambda.dill
dart compile kernel aws_smoke.dart -o .dart_tool/aws_smoke.dill
dart test
```

## Choose a program

| Program | How it runs | What to look for |
| --- | --- | --- |
| [native_invocation.dart](native_invocation.dart) | In memory with a local credential | The authorizer accepts the caller and the subscription handler admits it to a channel. |
| [lambda.dart](lambda.dart) | Inside the [deployed Lambda runtime](../DEPLOY.md) | The runtime keeps processing invocations until Lambda stops it. Accepted events are written to shared DynamoDB history. |
| [aws_smoke.dart](aws_smoke.dart) | Explicit [opt-in](../DEPLOY.md#check-live-delivery) with deployed endpoints, a test token and an authorized aggregate | Publishes a real test occurrence and waits for the matching event. On success it prints `Existing AWS deployment accepted and delivered the live occurrence.` The watch and client close on exit. |

A live smoke run leaves an occurrence in the configured history. Use a disposable
test aggregate. Follow the [cleanup instructions](../DEPLOY.md#remove-test-resources)
after testing a sample deployment.
