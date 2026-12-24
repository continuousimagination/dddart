// Exercise the built ZIPs as standalone apps, with their original Git dependencies.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { unzipSync } from 'fflate';
import { chromium } from 'playwright-core';

const root = new URL('../../', import.meta.url);
const { workflows } = JSON.parse(readFileSync(new URL('docs/quickstarts/workflows.json', root), 'utf8'));
const snippets = JSON.parse(execFileSync('bash', ['tool/documentation/validate.sh', 'snippets'], {
  cwd: root, encoding: 'utf8',
}));

function unpackAndRun(temp, name, ...steps) {
  const app = join(temp, name);
  const workflow = workflows.find(item => item.name === name);
  const zip = readFileSync(new URL('website/dist/downloads/' + name + '.zip', root));
  const entries = unzipSync(zip);
  const expected = workflow.files.map(file => name + '/' + file.destination);
  assert.deepEqual(Object.keys(entries).sort(), expected.sort(), 'Unexpected files in ' + name + '.zip');
  for (const [path, bytes] of Object.entries(entries)) {
    assert.ok(path.startsWith(name + '/') &&
      path.split('/').every(part => part && part !== '.' && part !== '..' && !/[\\:]/.test(part)),
      'Unsafe archive path: ' + path);
    const destination = join(temp, path);
    mkdirSync(dirname(destination), { recursive: true });
    writeFileSync(destination, bytes, { flag: 'wx' });
  }

  // Read the same command block used by the download guide. Only execute the
  // expected Dart commands, with explicit arguments and no shell evaluation.
  const source = file => snippets['docs/quickstarts/' + name + '/' + file].text;
  const commands = source('commands.sh').trim().split(/\r?\n/);
  assert.deepEqual(commands, ['dart pub get', ...steps], name + ' first-run instructions changed');
  for (const line of commands) {
    console.log(name + '.zip: ' + line);
    const [executable, ...args] = line.split(' ');
    const output = execFileSync(executable, args, {
      cwd: app, encoding: 'utf8', timeout: 180_000, stdio: ['ignore', 'pipe', 'inherit'],
    });
    if (args[0] === 'run' && args[1].endsWith('.dart')) {
      const run = workflow.runs.find(item => item.path === args[1]);
      assert.equal(output.replaceAll('\r\n', '\n'), source(run.stdoutFile), name + ' stdout');
    }
  }
  return app;
}

function checkTracker(temp) {
  const app = unpackAndRun(temp, 'task_tracker',
    'dart run build_runner build --delete-conflicting-outputs', 'dart analyze --fatal-infos',
    'dart test', 'dart run bin/tasks.dart');
  // Run each command in its own VM so a process-local map could not pass.
  const run = (...args) => execFileSync('dart', ['run', 'bin/tasks.dart', ...args], {
    cwd: app, encoding: 'utf8', timeout: 60_000,
  }).trim();
  const add = title => {
    const result = run('add', title);
    assert.match(result, /^Added [a-f0-9-]{36}$/);
    return result.slice('Added '.length);
  };
  const id = add('Renew library card');
  const milk = add('Buy milk');
  assert.equal(run('complete', id), 'Completed ' + id);
  assert.equal(run('open'), '[ ] Buy milk ' + milk);
  assert.equal(run('complete', id), 'Already complete');
  assert.deepEqual(run('list').split(/\r?\n/), [
    '[ ] Buy milk ' + milk, '[x] Renew library card ' + id,
  ]);
  console.log('Verified task tracker persistence, filtering and a repeat command in separate processes.');
}

async function checkBrowser(app) {
  // Serve only the two runtime assets, on a fresh loopback origin.
  const assets = new Map([
    ['/', ['text/html', readFileSync(join(app, 'web/index.html'))]],
    ['/main.dart.js', ['text/javascript', readFileSync(join(app, 'web/main.dart.js'))]],
  ]);
  const server = createServer((request, response) => {
    const asset = assets.get(request.url);
    if (!asset) return response.writeHead(404).end();
    const [type, bytes] = asset;
    response.writeHead(200, { 'Content-Type': type + '; charset=utf-8' }).end(bytes);
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  try {
    const origin = 'http://127.0.0.1:' + server.address().port;
    const browser = await chromium.launch({ channel: 'chrome' });
    try {
      const page = await browser.newPage({ viewport: { width: 360, height: 720 } });
      page.setDefaultTimeout(10_000);
      const failures = [];
      page.on('pageerror', error => failures.push(error.message));
      await page.goto(origin);
      const status = text => page.getByText(text, { exact: true }).waitFor();
      const field = page.getByLabel('Note text');
      const save = page.getByRole('button', { name: 'Save note' });
      const remove = page.getByRole('button', { name: 'Delete note' });

      await status('No saved note.');
      assert.equal(await remove.isDisabled(), true);
      for (const text of ['Ship the first version', 'Second edition — español']) {
        await field.fill(text);
        await save.click();
        await status('Saved. Refresh this page.');
        await field.fill('Unsaved edit');
        await page.reload();
        await status('Restored from IndexedDB.');
        assert.equal(await field.inputValue(), text, 'Expected the last committed note after reload');
      }
      assert.ok(await page.evaluate(async () => (await indexedDB.databases()).length > 0),
        'Expected a native IndexedDB database on the app origin');
      await remove.click();
      await status('No saved note.');
      await page.reload();
      await status('No saved note.');
      assert.equal(await field.inputValue(), '');
      assert.equal(await remove.isDisabled(), true);
      assert.deepEqual(failures, [], 'Browser errors');
    } finally {
      await browser.close();
    }
  } finally {
    await server[Symbol.asyncDispose]();
  }
}

const temp = mkdtempSync(join(tmpdir(), 'dddart-first-run-'));
try {
  unpackAndRun(temp, 'core', 'dart run bin/main.dart');
  const app = unpackAndRun(temp, 'indexeddb', 'dart compile js web/main.dart -o web/main.dart.js');
  await checkBrowser(app);
  checkTracker(temp);
  console.log('Verified core output and IndexedDB save, update, refresh and delete in the built ZIPs.');
} finally {
  rmSync(temp, { recursive: true, force: true });
}
