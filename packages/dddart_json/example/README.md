# dddart_json examples

Start with an order and inspect how its items and values are represented in JSON.

From the root of a DDDart checkout, run the following with the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_json/example
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart test
dart run serialization_example.dart
```

The tests check price arithmetic, edits and timestamps. Generation writes `.g.dart` parts under `lib/domain/`. Both programs run
in memory and exit. Look for `zip_code` and `zipCode` with the same value,
then an order total of `2649.96 USD`. Prices use integer cents and whole
quantities. This example accepts no fractional cents, so totals need no
rounding. The checks compare restored fields as well as IDs. Timing varies
with the machine.

Run `dart run enum_example_runner.dart` after generation. The restored order
should still have the `processing` status. For a standalone app with custom
identity codecs, see the [JSON quickstart](../../../docs/quickstarts/json/README.md).

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [enum_example_runner.dart](enum_example_runner.dart) | Local run | Preserve enum values through a JSON round trip. |
| [serialization_example.dart](serialization_example.dart) | Local run | Generate JSON for an order and change how fields are named. |
