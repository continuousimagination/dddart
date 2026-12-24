# DDDart examples

Start with a small Dart app or follow a reservation from its first domain
test to a working HTTP endpoint. The examples below include setup commands,
expected results and instructions for running with a local database.

- **New application** — Download the app from its guide on the website,
  or create the files by hand using the linked manifest. Start with [core](quickstarts/core/README.md).
- **Existing application** — [Add Git dependencies](GIT_INSTALLATION.md) to
  your app and keep its existing dependencies.
- **Working in this checkout** — [Run a package sample](#explore-a-package-sample)
  with its own setup instructions.

Before writing files, run `dart --version` and `git --version`. Check the
chosen guide’s SDK constraint and make sure Pub can reach Git and the package
registry. A [checkout](../pubspec.yaml) can have a different SDK range
from a [standalone app](quickstarts/core/pubspec.yaml.txt).

## Start with a complete application

| Goal | Example | What you need |
| --- | --- | --- |
| Model an aggregate and publish a local event | [Core](quickstarts/core/README.md) | Dart |
| Build a task list with filters, paging and safe updates | [Task tracker](quickstarts/task_tracker/README.md) | Native Dart and the SQLite library |
| Test a private rule through JSON, storage and HTTP | [Confirm a reservation](quickstarts/reservation/README.md) | Native Dart, SQLite and an ephemeral loopback port |
| Generate a JSON serializer for a model | [JSON](quickstarts/json/README.md) | Dart and the builders in the example pubspec |
| Layer environment variables over a YAML file | [Configuration](quickstarts/configuration/README.md) | Native Dart |
| Try SQL persistence without a server | [SQLite](quickstarts/sqlite/README.md) | Native Dart and the SQLite library |
| Save a note and reload it after refreshing the page | [IndexedDB](quickstarts/indexeddb/README.md) | Browser, Dart compiler and local static server |
| Store aggregates on a SQL server | [MySQL](quickstarts/mysql/README.md) | Disposable MySQL database |
| Store aggregates in collections | [MongoDB](quickstarts/mongodb/README.md) | Disposable MongoDB database |
| Store aggregates in DynamoDB | [DynamoDB Local](quickstarts/dynamodb/README.md) | DynamoDB Local without an AWS account |
| Read a public note and reject anonymous edits | [REST](quickstarts/rest/README.md) | Native Dart with a local test token |
| Receive a verified Slack command | [Slack server](quickstarts/slack_server/README.md) | Compile locally; configure a signing secret and Slack sender to run |

<a id="explore-a-package-sample"></a>

## Explore a specific integration

Each package guide lists its programs, inputs, commands and expected results.
[Get the checkout](#get-the-checkout) before running them.

| Goal | Package examples | What you need |
| --- | --- | --- |
| Publish after a save or reject a stale write | [Core](../packages/dddart/example/README.md) | Local Dart VM |
| Validate settings and choose a provider | [Configuration](../packages/dddart_config/example/README.md) | Local Dart VM |
| Map nested orders and collections | [JSON](../packages/dddart_json/example/README.md) | Local Dart VM and code generation |
| Add a custom query to a repository | [SQLite](../packages/dddart_repository_sqlite/example/README.md) | Local SQLite library and code generation |
| Query orders by value and customer | [MySQL](../packages/dddart_repository_mysql/example/README.md) | Disposable MySQL database |
| Swap between memory and document storage | [MongoDB](../packages/dddart_repository_mongodb/example/README.md) | Disposable MongoDB database |
| Create a table and query a secondary index | [DynamoDB](../packages/dddart_repository_dynamodb/example/README.md) | DynamoDB Local |
| Persist a note and reopen it in Chrome | [IndexedDB test](../packages/dddart_repository_indexeddb/README.md) | Browser and Dart test runner |
| Mix public reads and protected writes | [REST server](../packages/dddart_rest/example/README.md) | Local loopback server |
| Generate a typed HTTP client | [REST repository](../packages/dddart_repository_rest/example/README.md) | Local loopback server and code generation |
| Sign in from a CLI and clear the session | [REST client](../packages/dddart_rest_client/example/README.md) | Local server and browser for login |
| Subscribe to changes and resume polling | [Distributed events](../packages/dddart_events_distributed/example/README.md) | Local loopback server |
| Add live event delivery | [AppSync](../packages/dddart_events_appsync/example/README.md) | Local invocation or AWS account for live traffic |
| Persist event history | [DynamoDB history](../packages/dddart_events_dynamodb/example/README.md) | DynamoDB Local |
| Verify incoming payloads | [Webhooks](../packages/dddart_webhooks/example/README.md) | Local Dart tests |
| Verify commands and interactive messages | [Slack](../packages/dddart_webhooks_slack/example/README.md) | Local tests or Slack account for live traffic |

For platform requirements and other integrations, use the [package and adapter guide](CAPABILITIES.md).

## Get the checkout

A standalone download contains one application. Package examples need the full
repository, including its workspace and sibling packages. From a new parent
directory, run these commands in a terminal.

```sh
git clone https://github.com/continuousimagination/dddart.git
cd dddart
```

To match a published page, run `git checkout --detach <commit>` in this new clone.
If you see a placeholder, use the revision from **View source on GitHub**.
Check the [workspace SDK range](../pubspec.yaml) and run `dart pub get`.
Start the package guide’s commands here. Each new terminal starts from the same
repository root. Workspace pubspecs rely on this directory structure.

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

## Troubleshoot a run

| Symptom | Check |
| --- | --- |
| `git` missing or the SDK constraint fails | Check both version commands above and use the SDK range in the guide's linked manifest before running Pub |
| Works in the checkout but fails in a new app | Workspace resolution can supply siblings. Keep the Git ref and all root overrides from the standalone manifest, then inspect `dart pub deps` |
| `Undefined name 'jsonEncode'` or `jsonDecode` in a generated file | Import `dart:convert` in the source library with the `part` directive and generate again |
| `No named parameter` or a private-field diagnostic | Match fields with named parameters on the unnamed constructor, or map private state to a [storage record](quickstarts/reservation/README.md) |
| A warning says the analyzer may not fully support your current SDK version | [Check the build result](#analyzer-version-warning) before changing any dependencies |
| Pub cannot find a DDDart package | Use the linked example pubspec or follow [Git installation](GIT_INSTALLATION.md) |
| A generated library or type is missing | Run the quickstart's build step from the package owning the model |
| A browser build includes native IO | Move the native adapter to the server or choose a [browser-compatible composition](guides/contracts.md) |
| An external sample cannot connect | Review its service, address, credentials, and provider setup |

### Analyzer version warning

During `build_runner`, you may see “Your current `analyzer` version may not
fully support your current SDK version.” The generator uses an analyzer
package with its own supported language version. This can happen on a
supported SDK even when the example builds successfully.

1. Look for a successful build. If generation failed, start with the first
   error and the file it names. Check [private fields](SERIALIZATION.md#rebuild-private-state)
   if the generator cannot reconstruct the model.
2. Run `dart analyze`, then the tests or program in the guide. Compare the
   result with the expected output. If those pass, continue with the example.
3. Avoid adding the suggested latest `analyzer` or forcing an override.
   It can conflict with the [JSON builder](../packages/dddart_json/pubspec.yaml)
   and [SQLite generator](../packages/dddart_repository_sqlite/pubspec.yaml).
   If Pub reports “version solving failed” after you tried that change, undo
   just that change and run `dart pub get` again. For an existing app, inspect
   `dart pub deps` for other builders that constrain the same packages.
