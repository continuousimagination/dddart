# DDDart

DDDart is a set of Dart packages for keeping business rules in your model.
Start in memory, then add JSON, storage, HTTP or events as you need them.

- [Build your first model](docs/quickstarts/core/README.md): run an order example
  that saves an aggregate and reacts to a domain event.
- [Build a task tracker](docs/quickstarts/task_tracker/README.md) step by step,
  from a local event to a persistent task list with concurrent edits.
- [Confirm a reservation once](docs/quickstarts/reservation/README.md) with
  domain tests, generated JSON, SQLite and a local HTTP endpoint.
- [Find a runnable example](docs/QUICKSTARTS.md): generated JSON, database
  repositories, a public HTTP API, and more.
- [Choose packages](docs/CAPABILITIES.md): what each package does and where it runs.
- [Browse the guides](docs/README.md) or read the
  [online documentation](https://continuousimagination.github.io/dddart/).

For a new app, start with the standalone [core manifest](docs/quickstarts/core/pubspec.yaml.txt).
For an existing app, [add Git dependencies](docs/GIT_INSTALLATION.md).
In a checkout, [run a package sample](docs/QUICKSTARTS.md#explore-a-package-sample)
or see [development and validation](scripts/README.md).
DDDart packages are [MIT licensed](packages/dddart/LICENSE).
