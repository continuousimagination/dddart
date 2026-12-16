// Compare the published source, search data, and clickable directives with the checkout.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { posix } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = new URL('../../', import.meta.url);
const dist = new URL('website/dist/', root);
const json = url => JSON.parse(readFileSync(url, 'utf8'));
const index = new Map(json(new URL('search-index.json', dist)).map(entry => [entry.url, entry]));
const projects = json(new URL('tool/validation/inventory.json', root)).examples;
const workflows = json(new URL('docs/quickstarts/workflows.json', root)).workflows;
const snippets = JSON.parse(execFileSync('bash', ['tool/documentation/validate.sh', 'snippets'], { cwd: root, encoding: 'utf8' }));
const routeOverrides = json(new URL('website/src/lib/route-overrides.json', root));
const libraries = new Map(projects.map(project => [project.name, project.path + '/lib']));
const tracked = execFileSync('git', ['ls-files', '-z', '--', 'packages/*/example/*.dart', 'packages/*/example/pubspec.yaml'], {
  cwd: root, encoding: 'utf8',
}).split('\0').filter(source => source && !source.endsWith('.g.dart'));

const pages = new Map(tracked.map(source => {
  const slug = source.replace(/^packages\/([^/]+)\/example\//, '$1/').replace(/\.dart$/, '');
  return [source, `/dddart/examples/${slug}/`];
}));
for (const workflow of workflows) {
  const path = `quickstarts/${workflow.name}/`;
  const manifest = readFileSync(new URL('docs/' + path + 'pubspec.yaml.txt', root), 'utf8');
  const packageName = manifest.split('\n').find(line => line.startsWith('name:'))?.slice(5).trim();
  assert.ok(packageName, `Missing name in ${path}`);
  libraries.set(packageName, 'docs/' + path + 'lib');
  for (const { source, destination } of workflow.files) {
    pages.set('docs/' + path + source, '/dddart/examples/' + path + destination.replace(/\.dart$/, '') + '/');
  }
}

function xpath(url, expression) {
  const html = new URL(url.slice('/dddart/'.length) + 'index.html', dist);
  try {
    return execFileSync('xmllint', ['--html', '--nonet', '--nowarning', '--xpath', expression, fileURLToPath(html)], {
      encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
    });
  } catch (error) {
    if (/^XPath set is empty$/m.test(error.stderr)) return '';
    throw error;
  }
}

function hrefs(url, expression) {
  return [...xpath(url, expression).matchAll(/href="([^"]+)"/g)].map(match => match[1]);
}

let linkedDirectives = 0;
for (const [source, url] of pages) {
  const snippet = snippets[source];
  let code;
  if (snippet) {
    const lines = readFileSync(new URL(snippet.document, root), 'utf8').replaceAll('\r\n', '\n').split('\n');
    const start = snippet.line - 1;
    assert.equal(lines[start - 2], `<!-- dddart-source: ${source} -->`);
    const end = lines.indexOf('```', start);
    assert.equal(lines[end + 1], '<!-- /dddart-source -->');
    code = lines.slice(start, end).join('\n') + '\n';
    assert.ok(xpath(url, 'string(//div[@class="doc-edit"]/a/@href)').trim().endsWith('/' + snippet.document + '?plain=1#L' + snippet.line));
  } else {
    code = readFileSync(new URL(source, root), 'utf8');
  }
  assert.equal(index.get(url)?.text, code, `Search must index the complete file: ${source}`);
  const extension = posix.extname(source.replace(/\.txt$/, ''));
  const language = { '.dart': 'dart', '.yaml': 'yaml', '.html': 'html' }[extension] ?? 'text';
  const rendered = xpath(url, `string(//pre[@data-language="${language}"]/code)`);
  // Astro strips one final line ending; xmllint versions differ on adding one.
  const expected = code.replace(/\r\n/g, '\n').replace(/\n$/, '');
  assert.ok(rendered === expected || rendered === expected + '\n', `Changed rendered source: ${source}`);

  if (language !== 'dart') continue;
  const links = hrefs(url, '//pre/code//a/@href');
  for (const [, uri] of code.matchAll(/^\s*(?:import|export|part(?:\s+of)?)\s+['"]([^'"]+)['"]/gm)) {
    let target = posix.join(posix.dirname(source), uri);
    if (uri.startsWith('package:')) {
      const [packageName, ...path] = uri.slice('package:'.length).split('/');
      if (!libraries.has(packageName)) continue;
      target = posix.join(libraries.get(packageName), ...path);
    }
    if (pages.has(target)) {
      assert.ok(links.includes(pages.get(target)), `Missing clickable directive in ${source}: ${uri}`);
      linkedDirectives++;
    }
  }
}

const panels = { order: 'core/bin/main', repository: 'core/bin/repository', reservation: 'reservation/lib/reservation' };
for (const [panel, file] of Object.entries(panels)) {
  const code = xpath('/dddart/', `string(//*[@id="panel-${panel}"]//pre/code)`);
  const source = snippets[`docs/quickstarts/${file}.dart`].text;
  if (panel === 'order') {
    assert.ok(code.trim().startsWith('void place()') && code.includes('throw StateError') && code.includes('raiseEvent'));
    assert.ok(source.includes(code.trimEnd().replace(/^/gm, '  ')), 'Order preview must be an exact method from main.dart');
  } else assert.equal(code.trimEnd(), source.trimEnd(), `Homepage ${panel} tab`);
}

function guideUrl(projectPath) {
  const slug = routeOverrides[projectPath + '/README.md'] ?? projectPath.toLowerCase().replace(/^docs\//, 'reference/');
  return '/dddart/docs/' + slug + '/';
}

function checkPubspecLink(links, guide, source) {
  assert.ok(links.includes(pages.get(source)), `The guide must link to the on-site pubspec: ${guide}`);
}

for (const workflow of workflows) {
  const projectPath = 'docs/quickstarts/' + workflow.name;
  const pubspec = workflow.files.find(file => file.destination === 'pubspec.yaml');
  const guide = guideUrl(projectPath);
  checkPubspecLink(hrefs(guide, '//article//a/@href'), guide, projectPath + '/' + pubspec.source);
  const links = hrefs(guide, '//main//a/@href');
  assert.ok(links.includes(`/dddart/downloads/${workflow.name}.zip`), `Missing app download in ${guide}`);
  const expected = workflow.commandsFiles.filter(file => ['setup.sh', 'commands.sh'].includes(file))
    .map(file => snippets[projectPath + '/' + file].text.trim()).join('\n');
  const help = '//section[@data-quickstart]';
  const manifest = readFileSync(new URL(projectPath + '/pubspec.yaml.txt', root), 'utf8');
  const sdk = manifest.match(/sdk: '([^']+)'/)[1];
  const pin = manifest.match(/ref: (\w{40})/)[1];
  assert.ok(xpath(guide, `string(${help})`).includes(sdk), 'Missing Dart SDK range in '+guide);
  assert.ok(hrefs(guide, help + '//a/@href').some(link => link.endsWith('/commit/'+pin)), 'Missing pin in '+guide);
  if (workflow.runs.length) {
    assert.equal(xpath(guide, `string(${help}//div[@class="expected"]/pre)`).trim(),
      snippets[projectPath+'/'+workflow.runs[0].stdoutFile].text.trim(), guide + ' expected output');
  }
  assert.equal(xpath(guide, `string(${help}//pre/code)`).trim(), expected, `ZIP commands in ${guide}`);
  if (workflow.service !== 'none') {
    assert.ok(hrefs(guide, help + '//a/@href').some(link => link.startsWith('#start-')),
      `Missing database setup link in ${guide}`);
  }
  for (const { source } of workflow.files) {
    assert.ok(links.includes(pages.get(projectPath + '/' + source)), `Missing file ${source} in ${guide}`);
  }
}
for (const project of projects) {
  const guide = guideUrl(project.path);
  const links = hrefs(guide, '//article//a/@href');
  checkPubspecLink(links, guide, project.path + '/pubspec.yaml');
  for (const entry of project.entrypoints) {
    const source = project.path + '/' + entry.path;
    const url = pages.get(source);
    assert.ok(links.includes(url), `Example guide must link to the source page: ${source}`);
    const description = xpath(guide, `normalize-space(//article//tr[td[1]//a[@href="${url}"]]/td[3])`).trim();
    assert.ok(description, `Missing program description in ${guide}: ${source}`);
    assert.equal(index.get(url).description, description, `Search summary for ${source}`);
    assert.equal(xpath(url, 'normalize-space(//main/p[1])').trim(), description, `Page summary for ${source}`);
  }
}
// Search also finds orphan pages. Check readers can reach every indexed page by following links.
const origin = 'https://continuousimagination.github.io';
const reachable = new Set(['/dddart/']);
for (const page of reachable) {
  for (const href of hrefs(page, '//a/@href')) {
    const target = new URL(href, origin + page);
    if (target.origin === origin && index.has(target.pathname)) reachable.add(target.pathname);
  }
}
assert.deepEqual([...index.keys()].filter(url => !reachable.has(url)), [], 'Pages unreachable from the homepage');
console.log(`Verified ${pages.size} complete example sources, ${workflows.length + projects.length} guide pubspec links, search text and ${linkedDirectives} local directives.`);
