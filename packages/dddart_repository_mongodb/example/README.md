# dddart_repository_mongodb examples

Start the [disposable MongoDB service](../../../docs/quickstarts/mongodb/README.md#start-mongodb)
before running a database program. Use a fresh instance so the sample queries
see only the users created by that run.

From the root of a DDDart checkout, run the following with the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_repository_mongodb/example
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run basic_crud_example.dart
```

Expect John Doe to become John Smith, then `User not found (expected)`
after deletion. Run another file below with `dart run` from the same directory.
The programs use the `users` collection in `dddart_example` and remove their
sample users on success.

To try the same domain model without a database, run
`dart test test/repository_swapping_test.dart` after generation. The
[in-memory test](test/repository_swapping_test.dart) checks the user's name,
email and save timestamps. Expect `All tests passed!`.

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [basic_crud_example.dart](basic_crud_example.dart) | Local database | Store and retrieve a user as a MongoDB document. |
| [config_integration_example.dart](config_integration_example.dart) | Local database | Load connection settings and read back Config User. |
| [custom_interface_example.dart](custom_interface_example.dart) | Local database | Find Jane by email and both Does in email order. Limit the result to Jane. |
| [error_handling_example.dart](error_handling_example.dart) | Local database | Handle missing documents and a refused connection. Leave port 27018 unused. |
| [repository_swapping_example.dart](repository_swapping_example.dart) | Local database | Run the same create, update and delete workflow in memory and against MongoDB. |

The configuration program gives `MONGODB_*` environment settings precedence
over an optional `config.yaml` and then local defaults. Check them before
running it. For the disposable instance, use `127.0.0.1`, port `27017` and
`dddart_example` with no authentication settings.

Each program closes its connection and exits. Stop the disposable service
with `docker stop dddart-quickstart-mongo` when you finish.
