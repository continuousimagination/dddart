import { getEntry, render } from 'astro:content';
import workflows from '../../../docs/quickstarts/workflows.json';
import { readQuickstart, exampleFiles, readExample } from './example-files';
import { publishedRoutes } from './repository-docs';
import { doc } from './site';

export const apps = workflows.workflows.map(workflow => {
  const name = workflow.name;
  const path = 'docs/quickstarts/' + name;
  const files = exampleFiles.filter(file => file.projectPath === path);
  const manifest = readExample(files.find(file => file.name === 'pubspec.yaml')!);
  const sdk = /^\s*sdk:\s*['"]?([^'"\n]+)['"]?$/m.exec(manifest)?.[1];
  const refs = new Set(Array.from(manifest.matchAll(/^\s+ref: ([a-f0-9]{40})$/gm), m => m[1]));
  if (!sdk || refs.size !== 1) throw new Error('Missing SDK or inconsistent revision in ' + path);
  const commands = workflow.commandsFiles
    .filter(file => ['setup.sh', 'commands.sh'].includes(file))
    .map(file => readQuickstart(path + '/' + file).trimEnd()).join('\n');
  const output = workflow.runs[0]?.stdoutFile;
  return { ...workflow, path, files, sdk, pin: [...refs][0], commands,
    expected: output && readQuickstart(path + '/' + output).trimEnd(),
    guide: publishedRoutes.get(path + '/README.md')! };
});

export async function prerequisites(slug: string) {
  const entry = await getEntry('docs', 'docs/QUICKSTARTS.md');
  const { remarkPluginFrontmatter } = await render(entry!);
  const requirements = remarkPluginFrontmatter.prerequisites?.[doc(slug)];
  if (!requirements) throw new Error('Missing example catalog row for ' + slug);
  return requirements;
}
