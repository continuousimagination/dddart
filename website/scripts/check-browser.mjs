// Check the same built pages locally or against the published Pages URL.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { chromium } from 'playwright-core';

const dist = new URL('../dist/', import.meta.url);
const base = 'https://continuousimagination.github.io/dddart/';
const browser = await chromium.launch({ channel: 'chrome' });
try {
  const page = await browser.newPage({ viewport: { width: 1366, height: 900 }, reducedMotion: 'reduce' });
  page.setDefaultTimeout(12_000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('response', r => { if (!r.ok() && r.status() >= 400) errors.push(r.url()); });
  if (!process.argv.includes('--live')) {
    await page.route('**/*', route => {
      const url = new URL(route.request().url());
      assert.ok(url.href.startsWith(base), url.href);
      const path = url.pathname.slice('/dddart/'.length);
      const file = new URL(path.endsWith('/') || !path ? path+'index.html' : path, dist);
      assert.ok(file.href.startsWith(dist.href));
      return route.fulfill({ path: decodeURIComponent(file.pathname) });
    });
  }
  const go = path => page.goto(base + path);
  const jump = async (path, expected) => {
    await go(path);
    await page.waitForURL(base + expected);
  };
  await go('');
  assert.match(await page.locator('#panel-order pre').innerText(), /throw StateError/);
  await page.getByRole('link', {name:/Build a task tracker/}).click();
  await page.waitForURL(base+'docs/task-tracker/');
  assert.match(await page.locator('.expected').innerText(), /Completion events: 1/);
  await page.locator('.quickstart a[href$="#analyzer-version-warning"]').click();
  await page.waitForURL(base+'docs/examples/#analyzer-version-warning');
  await page.locator('#analyzer-version-warning').waitFor();
  await go('');
  await page.getByRole('tab', {name:'Confirm a reservation'}).click();
  await page.locator('#panel-reservation .code-caption').click();
  await page.waitForURL(base+'docs/reservation/');
  assert.match(await page.locator('.expected').innerText(), /One confirmation event/);
  await page.locator('header nav a').first().click();
  await page.waitForURL(base+'docs/overview/');
  const search = page.locator('#docs-search');
  await page.locator('.search-trigger').click();
  await page.waitForFunction(() => document.querySelector('.search-status').textContent.startsWith('Type to search'));
  const links = page.locator('.search-results a');
  const cases = {
    'what is dddart':'project/', overview:'overview/', 'getting started':'getting-started/',
    order:'getting-started/', tutorial:'getting-started/', download:'examples/', events:'packages/dddart/domain_events_guide/',
    installation:'reference/git_installation/', 'dddart_rest':'packages/dddart_rest/', 'aggregate root':'modeling/',
    'reservation quickstart':'reservation/', configuration:'configuration/', sqlite:'reference/quickstarts/sqlite/',
    'conditional requests':'packages/dddart_rest/#conditional-requests',
    'AggregateRoot':'reference/public_api/#type-dddart-AggregateRoot',
    'task tracker':'task-tracker/', 'list tasks':'task-tracker/#5-list-and-filter-tasks',
    pagination:'task-tracker/#5-list-and-filter-tasks',
    'schema migration':'task-tracker/#8-migrate-an-existing-database',
    'private field':'task-tracker/#3-restore-private-state-from-json',
    'list all':'repositories/#retrieve-multiple-records',
    'list all records':'repositories/#retrieve-multiple-records',
    'find all':'repositories/#retrieve-multiple-records', getAll:'repositories/#retrieve-multiple-records',
    'event publisher':'packages/dddart/domain_events_guide/#choose-an-event-bus-or-publisher',
    'invalid_dependency':'reference/git_installation/#private-apps-and-published-libraries',
    'analyzer':'examples/#analyzer-version-warning',
  };
  for (const [query, result] of Object.entries(cases)) {
    await search.fill(query);
    assert.equal(await links.first().getAttribute('href'), '/dddart/docs/'+result, query);
  }
  await search.fill('events');
  const total = Number((await page.locator('.search-status').innerText()).match(/of (\d+)/)[1]);
  await page.locator('.more-results').click();
  assert.equal(await links.count(), total);
  await search.press('ArrowUp');
  assert.equal(await links.last().getAttribute('data-selected'), 'true');
  await search.press('Escape');
  assert.ok(await page.locator('.search-trigger').evaluate(e => document.activeElement === e));
  await page.keyboard.press('Control+k');
  await search.fill('AggregateRoot');
  await search.press('Enter');
  await page.waitForURL(base+'docs/'+cases.AggregateRoot);
  await page.locator('#type-dddart-AggregateRoot').waitFor();
  await jump('docs/', 'docs/overview/');
  await jump('examples/', 'docs/examples/');
  await page.setViewportSize({width:375,height:812});
  const catalog = page.locator('#catalog');
  const rows = page.locator('article table tbody tr:visible');
  await catalog.locator('[name=mode]').selectOption('zip');
  assert.equal(await page.locator('article table a[download]:visible').count(), JSON.parse(
    readFileSync(new URL('../../docs/quickstarts/workflows.json', import.meta.url), 'utf8')).workflows.length);
  await catalog.locator('[name=needs]').selectOption('browser');
  assert.ok((await rows.allTextContents()).some(t => t.includes('IndexedDB')));
  await catalog.locator('button').click();
  await catalog.locator('[name=mode]').selectOption('checkout');
  await catalog.locator('input').fill('dddart_json');
  assert.match(await rows.first().innerText(), /nested orders/);
  await catalog.locator('button').click();
  for (const path of ['docs/examples/', 'docs/packages/', 'docs/reference/public_api/', 'docs/packages/dddart_rest/example/']) {
    await go(path);
    assert.ok(await page.evaluate(() => [...document.querySelectorAll('table')].every(t =>
      t.scrollWidth <= t.clientWidth+1 && t.querySelector('td').dataset.label)), 'Mobile tables in '+path);
  }
  await page.setViewportSize({width:640,height:320});
  await page.locator('.mobile-toggle').click();
  const bounds = await page.locator('#site-navigation').boundingBox();
  assert.ok(bounds.y + bounds.height <= 320);
  await page.locator('.mobile-search').click();
  await search.fill('rest');
  await search.press('Escape');
  assert.equal(await page.locator('.mobile-toggle').getAttribute('aria-expanded'), 'false');
  await page.setViewportSize({width:320,height:680});
  await go('docs/reference/git_installation/?via=docs&package=dddart_repository_sqlite&via=app#install-yaml');
  const installer = page.locator('#install-selector');
  const option = name => installer.locator('input[value="' + name + '"]');
  const sqlite = 'dddart_repository_sqlite';
  const config = 'dddart_config';
  const selection = (...names) => {
    const url = new URL(page.url());
    assert.deepEqual(url.searchParams.getAll('package'), names);
    assert.deepEqual(url.searchParams.getAll('via'), ['docs', 'app']);
    assert.equal(url.hash, '#install-yaml');
  };
  const yaml = page.locator('[data-install-yaml]');
  const warning = installer.locator('a[href$="#analyzer-version-warning"]');
  assert.match(await yaml.textContent(), /dddart_repository_sql:/);
  assert.match(await yaml.textContent(), /build_runner:/);
  assert.ok(await warning.isVisible());
  assert.ok(await option('dddart_json').isDisabled());
  await installer.locator('summary').click();
  await option(config).check();
  selection(sqlite, config);
  const shared = await yaml.textContent();
  assert.match(shared, /dddart_config:/);
  await page.reload();
  assert.ok(await option(config).isVisible());
  assert.ok(await option(config).isChecked());
  assert.equal(await yaml.textContent(), shared);
  await option(sqlite).uncheck();
  selection(config);
  assert.ok(!await option('dddart_json').isChecked());
  assert.doesNotMatch(await yaml.textContent(), /dddart_json:|build_runner:/);
  assert.ok(await warning.isHidden());
  const reset = installer.getByRole('button', { name: 'Reset to core' });
  await reset.click();
  selection();
  assert.doesNotMatch(await yaml.textContent(), /dddart_config:|build_runner:/);
  await page.goBack();
  selection(config);
  assert.ok(await option(config).isVisible());
  assert.ok(await option(config).isChecked());
  await page.goBack();
  selection(sqlite, config);
  assert.equal(await yaml.textContent(), shared);
  assert.ok(await option(sqlite).isChecked());
  await page.goForward();
  selection(config);
  assert.ok(!await option(sqlite).isChecked());
  await page.goForward();
  selection();
  assert.ok(await reset.isDisabled());
  await page.reload();
  assert.ok(await reset.isDisabled());
  assert.doesNotMatch(await yaml.textContent(), /dddart_config:|build_runner:/);
  await go('examples/quickstarts/reservation/bin/main/');
  await page.locator('pre a').filter({ hasText: 'record.dart' }).first().click();
  await page.waitForURL(base+'examples/quickstarts/reservation/lib/record/');
  await page.locator('.wrap-code').first().click();
  assert.ok(await page.locator('pre').first().evaluate(pre => pre.scrollWidth <= pre.clientWidth+1));
  assert.deepEqual(errors, []);
  console.log('Passed search, keyboard navigation, guide links, mobile catalog, installer and source checks.');
} finally {
  await browser.close();
}
