# dddart_repository_sqlite examples

Use a native Dart process with the
[SQLite shared library](../../../docs/quickstarts/sqlite/README.md) installed.

From the root of a DDDart checkout, run the following with the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_repository_sqlite/example
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run basic_crud_example.dart
```

Look for Alice's updated age of 29 and `User not found (as expected)` after
deletion. Run any other file below with `dart run` from the same directory.
Each program creates its own in-memory database, closes it and exits. No
database files or services remain.

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [basic_crud_example.dart](basic_crud_example.dart) | Local run | Save, reload, update and delete a user in SQLite. |
| [complex_aggregate_example.dart](complex_aggregate_example.dart) | Local run | Save an order, add its third item and check that deleting the order removes all three item rows. |
| [custom_repository_example.dart](custom_repository_example.dart) | Local run | Query active users in name order. Expect Ari, then Sam, and only Ari when the limit is one. |
