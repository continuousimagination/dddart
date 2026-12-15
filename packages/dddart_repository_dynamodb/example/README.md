# dddart_repository_dynamodb examples

Start [DynamoDB Local](../../../docs/quickstarts/dynamodb/README.md#start-dynamodb-local). Use a disposable instance for these examples.

From the root of a DDDart checkout, run the following with the [example pubspec](pubspec.yaml).

```sh
cd packages/dddart_repository_dynamodb/example
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart run basic_crud_example.dart
```

Expect John Doe to become John Smith, then `User not found (expected)` after
deletion. Run another file below with `dart run` in the same directory. The
programs create local tables as needed, remove sample items on success and
leave the tables available for another run.

## Choose a program

| Program | How it runs | What it shows |
| --- | --- | --- |
| [basic_crud_example.dart](basic_crud_example.dart) | Local database | Store, fetch and delete a user by ID. |
| [custom_interface_example.dart](custom_interface_example.dart) | Local database | Read Jane and John Doe in email order through a secondary index. |
| [error_handling_example.dart](error_handling_example.dart) | Local database | Reload after a simulated lost acknowledgment, then see a real stale write rejected. |
| [local_development_example.dart](local_development_example.dart) | Local database | Save, retrieve and delete Test Widget in the products table. |
| [table_creation_example.dart](table_creation_example.dart) | Local database | Create users and products tables locally. Inspect the printed AWS CLI and CloudFormation definitions. |

No AWS account is required. The printed AWS CLI command targets AWS by
default. Leave it unexecuted for this local exercise. Each program disposes
its client and exits. Stop the disposable service with
`docker stop dddart-quickstart-dynamo` to discard the local tables.
