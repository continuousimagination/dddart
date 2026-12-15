# dddart_repository_rest examples

Run a generated client against its matching Shelf server. Each program opens
a temporary loopback port, works with fresh in-memory data, closes the client
and server, and exits. You need a Dart VM and a DDDart checkout. No account,
credentials or separately running API are required.

From the checkout root, use the [example pubspec](pubspec.yaml) to generate
the serializers and repositories in `lib/user.g.dart` and `lib/product.g.dart`.

```sh
cd packages/dddart_repository_rest/example
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run basic_crud_example.dart
dart run authentication_example.dart
dart run custom_repository_example.dart
dart run error_handling_example.dart
dart test
```

## Choose a program

| Program | How it runs | What to expect |
| --- | --- | --- |
| [basic_crud_example.dart](basic_crud_example.dart) | Local run | Saves John Doe, updates his surname to Smith, preserves the creation time and confirms 404 after deletion. |
| [authentication_example.dart](authentication_example.dart) | Local run with synthetic credentials | Anonymous writes return 401. The authenticated request reads Alice Johnson. |
| [custom_repository_example.dart](custom_repository_example.dart) | Local run | The `Home & Office` filter returns the desk chair and lamp. The inclusive price range returns the chair and keyboard. |
| [error_handling_example.dart](error_handling_example.dart) | Local run with one simulated connection failure | A missing record maps to `notFound`, a repeated create-only write gets 412 and a transient read recovers on attempt two. |

Read the [shared API](lib/example_api.dart) alongside the
[user model](lib/user.dart). Both ends share the generated JSON contract.
The [product repository](lib/product.dart) adds paged reads in the library
that owns the generated part. Try `skip: 1, take: 1` in the category query.
The lamp is the second result in name order. Update the expected names when
experimenting because each program checks its results.

The tests cover malformed input, query encoding, pagination and invalid price
ranges. To try device login with a browser, follow the
[CLI example](../../dddart_rest_client/example/README.md).
