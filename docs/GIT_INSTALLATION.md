# Install DDDart from Git

Use the [quickstarts](QUICKSTARTS.md) for a new application. Their example
pubspecs contain the SDK constraint, dependency sources, and any overrides
needed by the sample.

The shared pin includes repository write timestamps and the generated
`persistedEntities` callback. You can [exercise both with JSON](quickstarts/json/README.md#give-custom-identities-a-codec).
It predates the checkout’s private-field diagnostic and webhook log
redaction. With this pin, keep private state behind an explicit storage
mapping and avoid forwarding raw webhook log records. The package examples
use the checkout’s own code.

## Add DDDart to an existing application

Run `dart --version` and `git --version`. Check your SDK against the
[standalone manifest](quickstarts/core/pubspec.yaml.txt) and confirm Pub
can reach GitHub and the package registry.

Choose a full commit SHA. Use it for every DDDart Git dependency in your app.
The [core example pubspec](quickstarts/core/pubspec.yaml.txt) shows a tested
revision. For each DDDart package you import, add a direct Git dependency under
`dependencies` in your application's `pubspec.yaml`:

```yaml
dependencies:
  dddart:
    git:
      url: https://github.com/continuousimagination/dddart.git
      ref: <full-commit-sha>
      path: packages/dddart
```

Replace the placeholder with the chosen SHA. For another package, use its
package name as the dependency key and its directory under `packages/` as the
path. Use an adapter's example pubspec to see its complete dependency graph:
for instance, [JSON](quickstarts/json/pubspec.yaml.txt) pulls in the serializer
and generator, and [SQLite](quickstarts/sqlite/pubspec.yaml.txt) also shows the
overrides needed for that adapter.

## Resolve sibling dependencies

Some packages already resolve their sibling packages from the Git checkout.
Others still declare hosted DDDart dependencies. When Pub tries to resolve such
a sibling from the hosted registry, add its Git entry under
`dependency_overrides` in your application's root pubspec, with the same SHA.
Keep direct dependencies for packages your code imports.

To generate both sections for any combination, use Bash and jq at the root
of a DDDart checkout. List each DDDart package you import. For example, an
app combining AppSync, DynamoDB history and Slack can run

```sh
bash tool/documentation/dependencies.sh dddart_events_appsync dddart_events_dynamodb dddart_webhooks_slack
```

[The script](../tool/documentation/dependencies.sh) reads the shared pin and
[package graph](../tool/validation/inventory.json). It prints YAML without
editing files. Merge the entries under the existing headings in your root
pubspec, replacing any older DDDart entries. The override list includes the
direct packages so every reference uses the same Git commit. Add third-party
packages your app imports and any build tools separately. See the
[JSON manifest](quickstarts/json/pubspec.yaml.txt) for a builder example.

Run `dart pub get` (or `flutter pub get` in a Flutter project) and commit the
application's `pubspec.lock` to record the resolved dependency graph.

## Core and IndexedDB

To use native browser persistence, add `dddart` and
`dddart_repository_indexeddb` from the same Git SHA. The adapter resolves core
and serialization from that checkout, so this combination needs no overrides.
If your code imports `dddart_serialization` or the native `idb_shim` factory,
declare those dependencies directly as well. The
[adapter pubspec](../packages/dddart_repository_indexeddb/pubspec.yaml)
declares the adapter's dependency constraints.

Follow the [IndexedDB guide](../packages/dddart_repository_indexeddb/README.md)
to supply an identity codec where needed, an aggregate encoder/decoder, and the
native browser factory.
