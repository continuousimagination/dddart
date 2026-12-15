# dddart_repository_mysql examples

Start the [disposable MySQL database](../../../docs/quickstarts/mysql/README.md#start-mysql).
Wait for the readiness check. Use a fresh terminal for the demo settings.

From the root of a DDDart checkout, run the following with the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_repository_mysql/example
dart pub get
dart run build_runner build --delete-conflicting-outputs
export MYSQL_HOST=127.0.0.1 MYSQL_PORT=3307 MYSQL_DATABASE=test_db MYSQL_USER=root MYSQL_PASSWORD=test_password
dart run basic_crud_example.dart
```

Look for `Update verified`, three items and `Order not found (expected)`
after deletion. Run any other file below with `dart run` in the same directory.
The programs create the `orders` and `order_item` tables and remove their own
sample rows on success. Use an empty database so the example queries see only
the rows they expect.

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [basic_crud_example.dart](basic_crud_example.dart) | Local database | Persist an order and its line items together. |
| [connection_management_example.dart](connection_management_example.dart) | Local database | Commit two orders, roll back a third by ID and verify that an unrelated order survives cleanup. |
| [custom_repository_example.dart](custom_repository_example.dart) | Local database | Find two orders for Alice and two orders worth at least $200. Check page ordering with a limit of one. |
| [error_handling_example.dart](error_handling_example.dart) | Local database | Catch a missing order and a refused connection. Leave port 13307 unused for this run. |

Each program closes its connections and exits. When finished, stop the
disposable database with `docker stop dddart-quickstart-mysql` and close the
terminal to discard the exported settings.
