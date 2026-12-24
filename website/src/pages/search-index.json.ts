import { getCollection } from 'astro:content';
import { readDocument, readExampleListings } from '../lib/documents';
import { readExample } from '../lib/example-files';
import { declarations } from '../lib/declarations';
import { guides } from '../lib/repository-docs';
import { doc } from '../lib/site';

// Short search synonyms are presentation metadata. The guide copy, names,
// section anchors and cross-references all come from the rendered collection.
const synonyms: Record<string, string[]> = {
  overview: ['overview', 'documentation', 'start here', 'tutorials'],
  project: ['what is dddart', 'dddart', 'ddd', 'ddd in dart'],
  'getting-started': ['getting started', 'get started', 'first app', 'order', 'place an order', 'tutorial', 'beginner', 'quickstart'],
  'reference/git_installation': ['install', 'installation', 'install dddart', 'pubspec', 'pub.dev', 'dart pub add', 'devdependencies', 'dart version', 'flutter'],
  examples: ['example', 'examples', 'quickstarts', 'download', 'downloads', 'zip', 'integrations'],
  configuration: ['configuration', 'settings'],
  'task-tracker': ['task tracker', 'task list', 'todo', 'to-do', 'step by step', 'build an app', 'task_tracker'],
  reservation: ['reservation', 'reservation quickstart', 'booking'],
  'packages/dddart_rest_client/example': ['device login', 'login'],
  modeling: ['entity', 'aggregate root', 'aggregate', 'value objects'],
  'packages/dddart/domain_events_guide': ['events', 'domain events', 'event bus', 'local events'],
  events: ['remote events', 'distributed events'],
  'reference/public_api': ['api', 'api reference'],
  http: ['rest', 'api server', 'http'],
  repositories: ['repository', 'repository pattern', 'in memory'],
  packages: ['platforms', 'supported platforms', 'adapters'],
  integrations: ['webhooks', 'webhook'],
  serialization: ['json', 'serialization'],
};

// Point common questions and actual diagnostics at the relevant part of a guide.
const sectionAliases: Record<string, Record<string, string[]>> = {
  repositories: {
    'retrieve-multiple-records': ['list all', 'list all records', 'getall', 'find all', 'findall', 'get all', 'get all records', 'list records', 'retrieve multiple records', 'query a repository'],
  },
  'task-tracker': {
    '5-list-and-filter-tasks': ['list tasks', 'filter', 'filter tasks', 'pagination', 'paging', 'limit offset', 'sqlite query'],
    '8-migrate-an-existing-database': ['migration', 'schema migration', 'sqlite migration', 'migrate sqlite', 'no column named', 'add column'],
    '3-restore-private-state-from-json': ['private field', 'private fields', 'cannot be reconstructed', 'private backing field'],
  },
  examples: {
    'analyzer-version-warning': ['analyzer', 'analyzer warning', 'analyzer version', 'version solving failed', 'analyzer may not fully support'],
  },
  'reference/git_installation': {
    'private-apps-and-published-libraries': ['invalid_dependency', 'publish_to', 'publish_to: none', 'git dependencies'],
  },
  'packages/dddart/domain_events_guide': {
    'choose-an-event-bus-or-publisher': ['event publisher', 'eventbus vs eventpublisher', 'local publisher'],
  },
};

export async function GET() {
  const entries = await getCollection('docs');
  const pages = await Promise.all(entries.map(readDocument));
  const incoming = new Map<string, Set<string>>();
  for (const page of pages) {
    for (const [url, label] of page.links) {
      if (!incoming.has(url)) incoming.set(url, new Set());
      if (label.length < 65) incoming.get(url)!.add(label);
    }
  }
  const index = pages.map(({ title, description, section, slug, headings }, i) => {
    const url = doc(slug);
    const guide = guides.find(guide => guide.slug === slug);
    const group = /^(website|scripts|tool\/)/.test(slug) ? 'Contributors'
      : guide || !slug.startsWith('packages/') ? 'Guides' : 'Packages';
    const sections = headings.filter(h => h.depth === 2 || h.depth === 3)
      .map(h => ({ name: h.text, id: h.slug }));
    for (const [id, aliases] of Object.entries(sectionAliases[slug] ?? {})) {
      const target = sections.find(section => section.id === id);
      if (!target) throw new Error('Missing search destination: ' + slug + '#' + id);
      Object.assign(target, { aliases });
    }
    if (slug === 'reference/public_api') {
      sections.push(...declarations.map(({ name, id }) => ({ name, id })));
    }
    return { title: guide?.label ?? title, heading: title, description, section, group, url,
      aliases: synonyms[slug] ?? [], terms: [slug.replace(/[\/_-]/g, ' '), ...incoming.get(url) ?? []],
      sections, text: entries[i].body };
  });
  const sources = (await readExampleListings()).map(file => ({
    title: file.name, description: file.description, section: file.projectLabel,
    group: 'Files', url: file.url, text: readExample(file),
  }));
  return Response.json([...index, ...sources]);
}
