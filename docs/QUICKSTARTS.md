# DDDart examples

Start with a small Dart app or follow a reservation from its first domain
test to a working HTTP endpoint. The examples below include setup commands,
expected results and instructions for running with a local database.

- **New application** — Create a fresh directory outside DDDart and use the
  chosen guide’s `pubspec.yaml` template. Start with [core](quickstarts/core/README.md).
- **Existing application** — [Add Git dependencies](GIT_INSTALLATION.md) to
  your app and keep its existing dependencies.
- **Working in this checkout** — [Run a package sample](#explore-a-package-sample)
  with its own setup instructions.

Before writing files, run `dart --version` and `git --version`. Check the
chosen guide’s SDK constraint and make sure Pub can reach Git and the package
registry. A [checkout](../pubspec.yaml) can have a different SDK range
from a [standalone app](quickstarts/core/pubspec.yaml.txt).

## Create the files automatically

With Bash, Git and jq in a checkout, run this from the repository root.
The first command writes the application files shown in the
[reservation guide](quickstarts/reservation/README.md). The remaining
commands install dependencies and run the example. Choose a new
directory whose parent exists.

```sh
bash tool/documentation/validate.sh create reservation --output=../booking &&
  cd ../booking &&
  dart pub get &&
  dart run build_runner build --delete-conflicting-outputs &&
  dart test &&
  dart run bin/main.dart
```

Expect three passing tests, a 200, a 409 and one confirmation event. The
program removes its temporary SQLite file. Replace `reservation` with another
[workflow name](quickstarts/workflows.json) to create that app and run the
commands in its guide instead.

## Start with a complete application

| Goal | Example | What you need |
| --- | --- | --- |
| Model an aggregate and publish a local event | [Core](quickstarts/core/README.md) | Dart |
| Test a private rule through JSON, storage and HTTP | [Confirm a reservation](quickstarts/reservation/README.md) | Native Dart, SQLite and an ephemeral loopback port |
| Generate a JSON serializer for a model | [JSON](quickstarts/json/README.md) | Dart and the builders in the example pubspec |
| Layer environment variables over a YAML file | [Configuration](quickstarts/configuration/README.md) | Native Dart |
| Try SQL persistence without a server | [SQLite](quickstarts/sqlite/README.md) | Native Dart and the SQLite library |
| Store aggregates on a SQL server | [MySQL](quickstarts/mysql/README.md) | Disposable MySQL database |
| Store aggregates in collections | [MongoDB](quickstarts/mongodb/README.md) | Disposable MongoDB database |
| Store aggregates in DynamoDB | [DynamoDB Local](quickstarts/dynamodb/README.md) | DynamoDB Local; no AWS account |
| Serve and fetch public resources over HTTP | [REST](quickstarts/rest/README.md) | Native Dart; no login or token |
| Receive a verified Slack command | [Slack server](quickstarts/slack_server/README.md) | Compile locally; configure a signing secret and Slack sender to run |

<a id="explore-a-package-sample"></a>

## Explore a specific integration

These examples use the DDDart checkout. The package guide explains how to run or
compile each one and what it needs.

| Goal | Where to look |
| --- | --- |
| Mix public reads and protected writes | [REST examples](../packages/dddart_rest/example/README.md) |
| Use conditional writes or publish after a save | [Core examples](../packages/dddart/example/README.md) |
| Persist in a browser | [IndexedDB guide](../packages/dddart_repository_indexeddb/README.md) |
| Subscribe without an AWS account | [HTTP polling example](../packages/dddart_events_distributed/example/README.md) |
| Add live event delivery | [AppSync examples](../packages/dddart_events_appsync/example/README.md) |
| Persist event history | [DynamoDB history example](../packages/dddart_events_dynamodb/example/README.md) |
| Receive events from other webhook senders | [Webhook examples](../packages/dddart_webhooks/example/README.md) |

For platform requirements and other integrations, use the [package and adapter guide](CAPABILITIES.md).

## Troubleshoot a run

| Symptom | Check |
| --- | --- |
| `git` missing or the SDK constraint fails | Check both version commands above and use the SDK range in the guide's linked manifest before running Pub |
| Works in the checkout but fails in a new app | Workspace resolution can supply siblings. Keep the Git ref and all root overrides from the standalone manifest, then inspect `dart pub deps` |
| `Undefined name 'jsonEncode'` or `jsonDecode` in a generated file | Import `dart:convert` in the source library with the `part` directive and generate again |
| `No named parameter` or a private-field diagnostic | Match fields with named parameters on the unnamed constructor, or map private state to a [storage record](quickstarts/reservation/README.md) |
| A warning says the analyzer may not fully support your current SDK version | Check that generation finished, run `dart analyze`, then run the documented program. The [builder dependency range](../packages/dddart_json/pubspec.yaml) constrains analyzer upgrades. Keep major tooling changes separate from your model |
| Pub cannot find a DDDart package | Use the linked example pubspec or follow [Git installation](GIT_INSTALLATION.md) |
| A generated library or type is missing | Run the quickstart's build step from the package owning the model |
| A browser build includes native IO | Move the native adapter to the server or choose a [browser-compatible composition](guides/contracts.md) |
| An external sample cannot connect | Review its service, address, credentials, and provider setup |
