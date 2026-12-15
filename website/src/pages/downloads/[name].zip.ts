import type { APIRoute } from 'astro';
import { strToU8, zipSync, type Zippable } from 'fflate';
import quickstarts from '../../../../docs/quickstarts/workflows.json';
import { exampleFiles, readExample } from '../../lib/example-files';

export function getStaticPaths() {
  return quickstarts.workflows.map(({ name }) => ({ params: { name } }));
}

export const GET: APIRoute = ({ params: { name } }) => {
  const project = 'docs/quickstarts/' + name;
  const files: Zippable = {};
  for (const file of exampleFiles.filter(file => file.projectPath === project)) {
    const path = `${name}/${file.name}`;
    if (path.split('/').some(part => !part || part === '.' || part === '..' || /[\\:]/.test(part))) {
      throw new Error(`Invalid quickstart archive path: ${path}`);
    }
    files[path] = strToU8(readExample(file));
  }
  if (!Object.hasOwn(files, `${name}/pubspec.yaml`)) throw new Error(`Missing pubspec for ${project}`);

  // ZIP stores local calendar fields. Fix those fields and the Unix regular-file mode.
  const archive = zipSync(files, { mtime: new Date(2000, 0, 1), os: 3, attrs: 0o100644 << 16 });
  return new Response(new Uint8Array(archive), {
    headers: {
      'Content-Type': 'application/zip',
      'Content-Disposition': `attachment; filename="${name}.zip"`,
    },
  });
};
