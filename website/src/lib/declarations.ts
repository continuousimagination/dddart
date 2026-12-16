import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { githubSource, repositoryRoot } from './repository';

// The documentation validator checks these export lists against the Dart barrels.
// Link directly declared, named types to their versioned source. A source location
// is for inspection only. The import is always the public enclosing library.
const inventory = readFileSync(join(repositoryRoot, 'docs/PUBLIC_API.md'), 'utf8');
const types = new Map<string, { name: string; uri: string; href: string; id: string }>();
for (const section of inventory.split(/^### /m).slice(1)) {
  const uri = section.match(/^`([^`]+)`/)?.[1];
  if (!uri) continue;
  const [pkg] = uri.split('/');
  for (const [, file, mode, names] of section.matchAll(/^- `'([^']+)'(?: (show|hide) ([^`]+))?`/gm)) {
    if (file.startsWith('package:')) continue;
    const path = `packages/${pkg}/lib/${file}`;
    const selected = names?.split(/,\s*/) ?? [];
    const lines = readFileSync(join(repositoryRoot, path), 'utf8').split('\n');
    lines.forEach((line, i) => {
      const match = /^(?:(?:abstract|base|sealed|final|interface|mixin) )*(?:class|enum|typedef|mixin|extension(?: type)?) ([A-Z]\w*)\b/.exec(line);
      if (!match) return;
      const name = match[1];
      if (mode && selected.includes(name) !== (mode === 'show')) return;
      const id = 'type-' + pkg + '-' + name;
      // Prefer the main import if a package also provides narrower barrels.
      if (types.has(id) && uri !== pkg + '/' + pkg + '.dart') return;
      types.set(id, { id, name, uri, href: githubSource(path) + '#L' + (i + 1) });
    });
  }
}
export const declarations = [...types.values()].sort((a,b) => a.name.localeCompare(b.name));
