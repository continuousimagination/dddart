#!/usr/bin/env bash
# Print a pasteable dependency block for a standalone Dart consumer.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
source "$root/tool/documentation/common.sh"
[[ $# -gt 0 ]] || fail 'Usage: dependencies.sh PACKAGE [PACKAGE ...]'
for name in "$@"; do
  [[ "$name" =~ ^dddart(_[a-z]+)*$ ]] || fail "Unknown DDDart package: $name"
done
jq -er --rawfile manifest "$root/docs/quickstarts/core/pubspec.yaml.txt" --args '
  ($manifest | capture("(?m)^ +url: (?<url>[^\\n]+)\\n +ref: (?<sha>[0-9a-f]{40})$") // error("Missing shared Git revision")) as $git |
  (.packages | map({key:.name, value:.allowedLocalPackages}) | from_entries) as $graph |
  ($ARGS.positional | unique) as $direct |
  ([$direct[] as $name | ($graph[$name] // error("Unknown DDDart package: " + $name))[]] | unique) as $all |
  def entry: "  \(.):\n    git:\n      url: \($git.url)\n      ref: \($git.sha)\n      path: packages/\(.)";
  "dependencies:", ($direct[] | entry), "dependency_overrides:", ($all[] | entry)
' "$@" < "$root/tool/validation/inventory.json"
