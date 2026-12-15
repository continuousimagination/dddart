// Compare the built downloads with the standalone applications tested by the docs workflow.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import { unzipSync, zipSync } from 'fflate';

const root = new URL('../../', import.meta.url);
const downloads = new URL('website/dist/downloads/', root);
const { workflows } = JSON.parse(readFileSync(new URL('docs/quickstarts/workflows.json', root), 'utf8'));
const snippets = JSON.parse(execFileSync('bash', ['tool/documentation/validate.sh', 'snippets'], {
  cwd: root, encoding: 'utf8',
}));

assert.deepEqual(readdirSync(downloads).sort(), workflows.map(({ name }) => name + '.zip').sort());
let count = 0;
for (const { name, files } of workflows) {
  const archive = readFileSync(new URL(name + '.zip', downloads));
  const contents = unzipSync(archive);
  const destinations = files.map(file => `${name}/${file.destination}`);
  assert.deepEqual(Object.keys(contents).sort(), destinations.sort(), `Unexpected files in ${name}.zip`);
  for (const { source, destination } of files) {
    const path = `docs/quickstarts/${name}/${source}`;
    const expected = snippets[path] ? Buffer.from(snippets[path].text) : readFileSync(new URL(path, root));
    assert.ok(expected.equals(contents[`${name}/${destination}`]), `Changed file in ${name}.zip: ${destination}`);
    count++;
  }
  // Repacking also catches duplicate entries, executable bits and build-dependent timestamps.
  const canonical = zipSync(contents, { mtime: new Date(2000, 0, 1), os: 3, attrs: 0o100644 << 16 });
  assert.ok(archive.equals(canonical), `Unexpected ZIP metadata or duplicate entries in ${name}.zip`);
}
console.log(`Verified ${count} application files in ${workflows.length} quickstart downloads.`);
