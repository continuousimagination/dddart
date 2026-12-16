#!/usr/bin/env bash
# Print dependency sections for a standalone Dart consumer. The website merges
# the same per-package sections from --catalog without running anything remotely.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
source "$root/tool/documentation/common.sh"
[[ $# -gt 0 ]] || fail 'Usage: dependencies.sh PACKAGE [PACKAGE ...] | --catalog'
if [[ $# != 1 || "$1" != --catalog ]]; then
  for name in "$@"; do
    [[ "$name" =~ ^dddart(_[a-z]+)*$ ]] || fail "Unknown DDDart package: $name"
  done
fi
# A package may need generation for its own tests without supplying a builder
# to applications (for example the shared SQL library).
builders=()
for file in "$root"/packages/dddart*/build.yaml; do
  path=${file%/build.yaml}
  builders+=("${path##*/}")
done
jq -er --rawfile manifest "$root/docs/quickstarts/core/pubspec.yaml.txt" \
  --rawfile json_app "$root/docs/quickstarts/json/pubspec.yaml.txt" \
  --argjson builders "$(printf '%s\n' "${builders[@]}" | jq -Rn '[inputs]')" --args '
  ($manifest | gsub("\r";"")) as $core |
  ($core | capture("(?m)^ +url: (?<url>[^\\n]+)\\n +ref: (?<sha>[0-9a-f]{40})$") // error("Missing shared Git revision")) as $git |
  ($core | capture("(?m)^  sdk: [\\x27\\x22]?(?<range>[^\\x22\\x27\\n]+)[\\x27\\x22]?$").range // error("Missing SDK range")) as $sdk |
  ($json_app | gsub("\r";"") | capture("(?m)^(?<line>  build_runner: [^\\n]+)$").line // error("Missing build_runner")) as $runner |
  (.packages | map({key:.name, value:.allowedLocalPackages}) | from_entries) as $graph |
  {
    sdk: $sdk, revision: $git.sha,
    entries: ((.packages | map({
      key: .name,
      value: "  \(.name):\n    git:\n      url: \($git.url)\n      ref: \($git.sha)\n      path: \(.path)"
    }) | from_entries) + {build_runner: $runner}),
    sections: ["dependencies", "dev_dependencies", "dependency_overrides"],
    packages: (.packages | map(
      .name as $name |
      ($builders | index($name) != null) as $generates |
      # The generated model examples import all three libraries directly.
      (if $generates then [$name, "dddart", "dddart_json", "dddart_serialization"] else [$name] end | unique) as $direct |
      {key: $name, value: {
        dependencies: $direct,
        dev_dependencies: (if $generates then ["build_runner"] else [] end),
        dependency_overrides: ([$direct[] as $p | ($graph[$p] - [$p])[]] | unique)
      }}
    ) | from_entries)
  } as $catalog |
  if $ARGS.positional == ["--catalog"] then $catalog else
    [$ARGS.positional[] as $name | $catalog.packages[$name] // error("Unknown DDDart package: " + $name)] as $picks |
    $catalog.sections[] as $section |
    ([$picks[][$section][]] | unique) as $names |
    select($names | length > 0) |
    ($section + ":"), ($names[] | $catalog.entries[.])
  end
' -- "$@" < "$root/tool/validation/inventory.json"
