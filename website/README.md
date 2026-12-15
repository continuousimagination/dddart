# Develop the DDDart website

The [public documentation](https://continuousimagination.github.io/dddart/) is
built with Astro and served by GitHub Pages. The Node constraint and site
dependencies are in [package.json](package.json).

## Preview and test

From this directory:

```sh
npm ci
ASTRO_TELEMETRY_DISABLED=1 npm run dev
ASTRO_TELEMETRY_DISABLED=1 npm run check
```

Follow the printed local URL under `/dddart/`. Use `npm run preview` for the
built site. The check builds the site, verifies links, anchors, metadata,
assets and search data, and runs the site checker regression tests. It uses
Bash, jq and `xmllint` (on Ubuntu, install `libxml2-utils`).
[Documentation validation](../tool/documentation/README.md) checks that Dart
examples still work.

## Edit a guide

Open [the repository documentation index](../docs/README.md) to review a
guide, or use **View source on GitHub** on the published site. Both lead to the
same Markdown file. The GitHub link opens the file at the revision used for the
build. In a pull request, the Pages workflow supplies its head commit.

The first heading supplies the title and its first
paragraph supplies the search description. Write ordinary relative links to
other guides, sections, examples, and source files. Astro resolves them from
the Markdown file's directory when building the site.

Register a new document in the [documentation inventory](../tool/documentation/surfaces.json).
Current Markdown documents get a page and a full-text search entry. The
[navigation map](src/lib/navigation.json) groups the sidebar links and sets
their labels and reading order. Each link uses an existing documentation URL.
Document URLs follow the repository paths, with
[explicit routes](src/lib/route-overrides.json) for established shorter URLs.
The [documentation contributor guide](../tool/documentation/README.md) explains
how to include and check runnable examples.

## Browse example source

The [reservation walkthrough](../docs/quickstarts/reservation/README.md)
connects the tested model to generated JSON, SQLite and an HTTP command.
Each standalone guide offers a ZIP download of its application. The
[download check](scripts/check-downloads.mjs) compares the extracted files
with the same snippets and manifests that the documentation tests use.

Each tracked, handwritten Dart file in a package example project gets a source
page and a search entry. Follow a filename from an example README, then click
an import or part directive to read another published file. The project file
list also includes supporting files that have no incoming imports. Entrypoint
descriptions on the source pages and in search come from the third column
in the package example README. Edit that cell to update all three views.
The [example inventory](../tool/validation/inventory.json) determines which
programs CI runs. The second table column tells readers what they need.
Example project pubspecs also open on the site. The
[quickstart workflows](../docs/quickstarts/workflows.json) supply each quickstart's
application files and filenames, so a link to a `pubspec.yaml.txt` template opens
a copyable `pubspec.yaml` listing. Edit inline quickstart examples in their
Markdown guides. Astro and the quickstart tests use the same extractor, and
**View source on GitHub** opens the owning guide at the snippet. Edit standalone
package examples in their Dart files.

## Publish

The [Website workflow](../.github/workflows/pages.yml) builds and checks the
site when its inputs change. It deploys from `main` to GitHub Pages. The
[Documentation workflow](../.github/workflows/documentation.yml) checks guides
throughout the repository. See [Actions](https://github.com/continuousimagination/dddart/actions)
for current runs.
