// Only the display names live here. dependencies.sh supplies every package
// combination, dependency constraint and Git source at build time.
export const choices = {
  dddart: 'Core model',
  dddart_json: 'Generated JSON',
  dddart_repository_sqlite: 'SQLite · native',
  dddart_repository_indexeddb: 'IndexedDB · browser',
  dddart_config: 'Configuration',
  dddart_serialization: 'Serializers and codecs',
  dddart_rest: 'HTTP server',
  dddart_rest_client: 'Authenticated HTTP client',
  dddart_repository_rest: 'HTTP repository',
  dddart_repository_mysql: 'MySQL',
  dddart_repository_mongodb: 'MongoDB',
  dddart_repository_dynamodb: 'DynamoDB',
  dddart_events_distributed: 'HTTP event polling',
  dddart_events_appsync: 'AppSync live delivery',
  dddart_events_dynamodb: 'DynamoDB event history',
  dddart_webhooks: 'Webhook receiver',
  dddart_webhooks_slack: 'Slack commands',
  dddart_repository_sql: 'Shared SQL contracts',
};

export type InstallCatalog = {
  revision: string;
  sdk: string;
  sections: string[];
  entries: Record<string, string>;
  packages: Record<string, Record<string, string[]>>;
};

export function selectedPackages(search: string) {
  const selected = new Set(['dddart']);
  for (const name of new URLSearchParams(search).getAll('package')) {
    if (Object.hasOwn(choices, name)) selected.add(name);
  }
  return selected;
}

// Only share explicit choices. Core is always present and the catalog adds
// required packages, which should disappear when their adapter is removed.
export function selectionUrl(href: string, selected: ReadonlySet<string>) {
  const url = new URL(href);
  url.searchParams.delete('package');
  for (const name of Object.keys(choices)) {
    if (name !== 'dddart' && selected.has(name)) url.searchParams.append('package', name);
  }
  return url;
}

// Merge each section independently. A direct dependency can also appear
// under overrides when another package refers to it through a hosted source.
export function installBlock(catalog: InstallCatalog, selected: string[]) {
  const sections = Object.fromEntries(catalog.sections.map(section => {
    const packages = selected.flatMap(name => catalog.packages[name][section]);
    return [section, [...new Set(packages)].sort()];
  }));
  const lines = catalog.sections.flatMap(section => {
    const keys = sections[section];
    return keys.length ? [section + ':', ...keys.map(key => catalog.entries[key])] : [];
  });
  return {
    yaml: lines.join('\n') + '\n',
    dependencies: sections.dependencies,
    generate: sections.dev_dependencies.includes('build_runner'),
  };
}
