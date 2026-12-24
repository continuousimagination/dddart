# Install DDDart from Git

Keep your existing Dart or Flutter project and add just the DDDart packages
it uses. For a new application, the [quickstarts](QUICKSTARTS.md) already
include a complete `pubspec.yaml`.

## Private apps and published libraries

For a **private app**, put `publish_to: none` in `pubspec.yaml` once, at the
same level as `name` and `dependencies`. This prevents accidental publication
and clears Dart's [`invalid_dependency` warning](https://dart.dev/tools/diagnostics/invalid_dependency)
for Git dependencies.

For a **library you plan to publish on pub.dev**, leave it publishable.
Use hosted versions of its dependencies before publishing. If a DDDart
package you need is only available from Git, try it in a separate private
app until a hosted release is available.

## Add DDDart to an existing application

1. Run `dart --version` and `git --version`. Check the SDK range in the
   [core manifest](quickstarts/core/pubspec.yaml.txt). Pub needs access to
   GitHub and the package registry. For Flutter, check the Dart SDK bundled
   with `flutter --version`.
2. Start with `dddart` for the model. Check [platform support](CAPABILITIES.md)
   before adding adapters. For example, Flutter web can use IndexedDB.
   The SQLite adapter needs a native SQLite library. Keep database credentials
   on a trusted server and use an HTTP client from the app.
3. Use the [online package selector](https://continuousimagination.github.io/dddart/docs/reference/git_installation/)
   or copy the `dependencies` section from the [core manifest](quickstarts/core/pubspec.yaml.txt).
   Merge entries under the matching headings in your application's
   `pubspec.yaml`. Keep your other dependencies and include each heading only
   once. In a workspace, put overrides in the root manifest and declare direct
   dependencies in the package that imports them.
4. Run `dart pub get` or `flutter pub get` from your app directory.
   Commit the application's `pubspec.lock` to record the resolved packages.

The [public API](PUBLIC_API.md) describes the intended 1.0 compatibility
contract. Individual packages still have 0.x versions. Use the same tested
Git revision for all DDDart packages, including overrides. The linked
manifests pin a commit with the [private-field diagnostic](SERIALIZATION.md#rebuild-private-state)
and [webhook log redaction](../packages/dddart_webhooks/README.md#errors-and-deployment).
When upgrading, update the pins together and rerun your tests.

## Check the import

With `dddart` installed, create `bin/check_dddart.dart` in your project.
This short program creates an ID and reconstructs it from its text.

<!-- dddart-source: docs/quickstarts/core/bin/check_dddart.dart -->
```dart
import 'package:dddart/dddart.dart';

void main() {
  final id = UuidValue.generate();
  final copy = UuidValue.fromString(id.uuid);
  if (copy != id) throw StateError('The identity changed');
  print('DDDart is ready');
}
```
<!-- /dddart-source -->

Run the check from the app directory.

<!-- dddart-source: docs/quickstarts/core/install_commands.sh -->
```sh
dart run bin/check_dddart.dart
```
<!-- /dddart-source -->

Expect one line.

<!-- dddart-source: docs/quickstarts/core/expected/check_dddart.txt -->
```text
DDDart is ready
```
<!-- /dddart-source -->

The file is safe to remove after the check. To try a business rule next,
use the [order example](quickstarts/core/README.md#model-and-publish-an-order).

## Resolve sibling dependencies

Some packages refer to other DDDart packages through the hosted registry.
The selector supplies Git entries for those siblings under
`dependency_overrides`, including siblings you also import directly.
Replace older DDDart entries and remove stale overrides when changing
your selection. Add third-party libraries your own code imports separately.

Packages that supply builders include the direct imports for generated JSON
models and a `build_runner` entry under `dev_dependencies`. If you already
use that tool, keep a compatible constraint. After adding an annotated model
and its `part` directive, run `dart run build_runner build`.
Follow the [JSON generation example](quickstarts/json/README.md) or
[check an analyzer version warning](QUICKSTARTS.md#analyzer-version-warning).

From a DDDart checkout, you can get the same dependency sections with Bash
and jq. Run the following at the repository root for a model with SQLite
storage.

```sh
bash tool/documentation/dependencies.sh dddart dddart_repository_sqlite
```

List any combination of DDDart packages your code imports. The
[script](../tool/documentation/dependencies.sh) reads the [package graph](../tool/validation/inventory.json)
and the quickstart manifests. It prints YAML without modifying your app.

## Core and IndexedDB

For browser storage, choose `dddart` and `dddart_repository_indexeddb`.
If you also import `dddart_serialization` or the native `idb_shim` factory,
declare those dependencies directly. The
[adapter pubspec](../packages/dddart_repository_indexeddb/pubspec.yaml)
shows its dependency constraints.

Follow the [IndexedDB guide](../packages/dddart_repository_indexeddb/README.md)
to supply the native browser factory, an aggregate encoder and decoder,
and any custom identity codecs.
