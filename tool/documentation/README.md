# Maintain DDDart documentation

Use [the documentation index](../../docs/README.md) for user guides. When you
change a behavior, update its package or contract guide and check the example
that demonstrates it. Keep dependency constraints in the example pubspec and
tool settings in their manifests. Link to those files from the guides.

## Edit a guide or example

- Put complete standalone applications under [docs/quickstarts](../../docs/quickstarts/).
  Keep package-specific instructions next to the package or its examples. Put
  release notes in the package changelog and use GitHub for issues and reviews.
- Register new Markdown, MDX, or RST documents in
  [surfaces.json](surfaces.json). Release notes use the historical category;
  user and contributor guides use the current category. Astro publishes the
  current Markdown directly. Each page’s **View source on GitHub** link opens the
  same source file for review.
- Edit a quickstart's code in the fenced block where readers see it. The opening
  marker names the file to create, for example
  `<!-- dddart-source: docs/quickstarts/sqlite/lib/note.dart -->`.
  Follow the closing fence with `<!-- /dddart-source -->`. Each marked path has
  one owning guide. The test runner extracts the block into a temporary file,
  and Astro reads the same block for its source page. Configuration, commands
  and expected output can use the same format. Linked pubspecs and standalone
  package examples are ordinary files.
- Record how each sample runs in the
  [shared validation inventory](../validation/inventory.json). Its example
  README starts with a command to run one program from the checkout. Describe
  each program in its README table. Astro reuses that description on the source
  page and in search. The inventory records how the program is tested. Keep CI
  instructions in the contributor guides. Put
  standalone file names, commands, required services, and expected output in
  [workflows.json](../../docs/quickstarts/workflows.json).

## Check your changes

Run from the repository root:

```sh
bash tool/documentation/validate.sh check
bash tool/documentation/self_test.sh --static
```

The fast check validates snippet ownership, document links and anchors, checks
sample tables and the homepage examples, and compares public exports and
package listings with their sources. It also rejects copied dependency
constraints and tool version instructions. For website routes and search, see
[website checks](../../website/README.md#preview-and-test).

## Create a standalone application

From a checkout, `bash tool/documentation/validate.sh create reservation --output=../booking`
copies all the application inputs into a new directory. It leaves service
startup and execution to the reader. Both this command and the validator
use the same source blocks and destinations. Use
[dependencies.sh](dependencies.sh) for an [existing app](../../docs/GIT_INSTALLATION.md).

## Exercise a standalone application

```sh
bash tool/documentation/validate.sh run json --source=git
bash tool/documentation/validate.sh all --service-kind=none
bash tool/documentation/validate.sh all --service-kind=mysql
bash tool/documentation/validate.sh all --service-kind=mongo
bash tool/documentation/validate.sh all --service-kind=dynamodb
bash tool/documentation/self_test.sh
```

Use Bash, jq, Git, and standard Unix tools for the fast checks. Execution also
needs Dart, Node, tar, and GNU `timeout` (provided by `coreutils` on macOS).
Resolve dependencies with `dart pub get` and check the example pubspecs and
[website manifest](../../website/package.json) for the runtime constraints.

The default mode stages each DDDart dependency from a Pub archive, then
executes the example in a fresh application directory. It resolves dependencies,
runs the guide’s commands, analyzes the finished app, checks output, and removes the
temporary files. In Git mode the example uses its actual manifest and verifies
the resolved lockfile revision. The
[core example pubspec](../../docs/quickstarts/core/pubspec.yaml.txt) pins the
shared Git revision; the check requires every standalone example to use it.
Keep those Git entries aligned when updating the pin. CI exercises both
sources for every workflow, including the three disposable database jobs.
Run `dart test` in the documented commands for any workflow with test files.

Start the disposable services described in the corresponding
[quickstarts](../../docs/QUICKSTARTS.md) for service lanes. Plain `all` requires
all declared services. Native/liveness checks that need deployment or
credentials are covered separately in each package guide.

The [Documentation workflow](../../.github/workflows/documentation.yml) runs
the fast check. The [Test workflow](../../.github/workflows/test.yml) defines the
execution lanes. See [Actions](https://github.com/continuousimagination/dddart/actions)
for current workflow status. Run the affected execution lanes locally
when changing API behavior or example code. Local archive and Git runs test
those sources; a hosted release needs separate verification against the
published packages.
