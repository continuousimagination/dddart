// Compare the browser's YAML with the CLI for every option and mixed selections.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { choices, installBlock, selectedPackages } from '../src/lib/install.ts';

const root = new URL('../../', import.meta.url);
const generate = (...args) => execFileSync('bash', ['tool/documentation/dependencies.sh', ...args], {
  cwd: root, encoding: 'utf8',
});
const catalog = JSON.parse(generate('--catalog'));
const { packages } = JSON.parse(readFileSync(new URL('tool/validation/inventory.json', root), 'utf8'));
const jsonApp = readFileSync(new URL('docs/quickstarts/json/pubspec.yaml.txt', root), 'utf8');
const runner = /^  build_runner: .+$/m.exec(jsonApp)[0];
const names = packages.map(item => item.name).sort();
assert.deepEqual(Object.keys(choices).sort(), names, 'Every package should be selectable');
assert.deepEqual(Object.keys(catalog.packages).sort(), names);
assert.deepEqual([...selectedPackages('?package=missing&package=constructor')], ['dddart']);
for (const name of names) {
  assert.deepEqual([...selectedPackages('?package=' + name)], [...new Set(['dddart', name])]);
}

const combinations = [
  ...names.map(name => ['dddart', name]),
  ['dddart', 'dddart_events_appsync', 'dddart_events_dynamodb', 'dddart_webhooks_slack'],
  ['dddart', 'dddart_repository_sqlite', 'dddart_events_distributed', 'dddart_json'],
  names,
];
for (const selected of combinations) {
  const { yaml, dependencies, generate: builder } = installBlock(catalog, selected);
  assert.equal(yaml, generate(...selected), selected.join(', '));
  assert.ok(selected.every(name => dependencies.includes(name)));
  assert.equal(builder, selected.some(name => existsSync(new URL(`packages/${name}/build.yaml`, root))));
  assert.equal(yaml.includes(runner), builder);
  const included = new Set(dependencies);
  for (const name of dependencies) {
    const pkg = packages.find(item => item.name === name);
    for (const sibling of pkg.allowedLocalPackages) included.add(sibling);
  }
  const pinned = [...yaml.matchAll(/\bref: ([a-f0-9]{40})\n +path: packages\/(\w+)/g)];
  assert.deepEqual(new Set(pinned.map(match => match[2])), included);
  assert.ok(pinned.every(match => match[1] === catalog.revision));
}
const manifest = readFileSync(new URL('docs/quickstarts/core/pubspec.yaml.txt', root), 'utf8');
const core = manifest.slice(manifest.indexOf('dependencies:')).replaceAll('\r\n', '\n');
assert.equal(installBlock(catalog, ['dddart']).yaml, core);
const sqlite = installBlock(catalog, ['dddart_repository_sqlite']);
assert.ok(sqlite.generate);
assert.deepEqual(sqlite.dependencies, ['dddart', 'dddart_json', 'dddart_repository_sqlite', 'dddart_serialization']);
assert.ok(sqlite.yaml.includes('  dddart_repository_sql:'));

// Verify the initial server-rendered block and the data actually shipped to browsers.
if (!process.argv.includes('--source-only')) {
  const page = fileURLToPath(new URL('website/dist/docs/reference/git_installation/index.html', root));
  const xpath = path => execFileSync('xmllint', ['--html', '--nonet', '--nowarning', '--xpath', path, page], {
    encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
  }).trim();
  const selector = '//*[@id="install-selector"]';
  assert.equal(xpath(`string(${selector}//code[@data-install-yaml])`), core.trim());
  assert.deepEqual(JSON.parse(xpath(`string(${selector}/@data-catalog)`)), catalog);
  const options = xpath(`${selector}//input/@value`);
  assert.deepEqual([...options.matchAll(/value="([^"]+)"/g)].map(match => match[1]).sort(), names);
}
console.log(`Matched ${combinations.length} install selections across ${names.length} packages with the dependency helper.`);
