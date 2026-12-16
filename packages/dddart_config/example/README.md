# dddart_config examples

Use native Dart in a [DDDart checkout](../../../docs/QUICKSTARTS.md#get-the-checkout). These
programs read local settings and exit. They need no credentials or running
services. Use test values for the `MYAPP_` and `DEMO_` environment variables.

From the checkout root, use the [example pubspec](pubspec.yaml) and supplied
[config.yaml](config.yaml).

```sh
cd packages/dddart_config/example
dart pub get
dart run basic_usage.dart
MYAPP_DATABASE_HOST=example.test dart run basic_usage.dart
```

With a clean environment, the first run shows `Database host: localhost`.
The second shows `Database host: example.test`. Neither changes the YAML file.

## Choose a program

Run `dart run` followed by a filename from this directory. The programs only
display selected fields. Keep passwords and tokens out of displayed fields.

| Program | How it runs | What to look for |
| --- | --- | --- |
| [basic_usage.dart](basic_usage.dart) | Reads YAML and `MYAPP_` overrides | Typed settings, a missing-key error and a conversion error caught by the example. Only the presence of a token is reported. |
| [reload_example.dart](reload_example.dart) | Creates and removes a temporary YAML file | Two rejected updates keep port 8080. The final update uses 9090 and enables verbose logging. |
| [section_access.dart](section_access.dart) | Reads YAML and `MYAPP_` overrides | Nested keys such as `connection.timeout` appear in the database section. The sample prints a connection string without opening a connection. |
| [underscore_demo.dart](underscore_demo.dart) | Reads only `DEMO_` overrides | Run `DEMO_DATABASE_MAX__CONNECTIONS=100 dart run underscore_demo.dart` to see `100` at `database.max_connections`. |
| [validation_example.dart](validation_example.dart) | Validates YAML and `MYAPP_` overrides, then tries an empty source | The supplied configuration passes. The empty source produces two expected failures. An invalid override on the first check exits with code 1. |

Run `dart test` here to check that failed reloads preserve active settings and
synthetic credentials stay out of output.
