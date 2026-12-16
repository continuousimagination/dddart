import { getEntry, render, type CollectionEntry } from 'astro:content';
import { exampleFiles, exampleUrl, packageExamples } from './example-files';
import { publishedRoutes, sectionFor } from './repository-docs';

export async function readDocument(entry: CollectionEntry<'docs'>) {
  const { Content, headings, remarkPluginFrontmatter } = await render(entry);
  const title = headings.find(heading => heading.depth === 1)?.text;
  const description = remarkPluginFrontmatter.description;
  if (!title || !description) throw new Error(`Expected a title and introduction in ${entry.id}`);
  return {
    Content, headings, title, links: remarkPluginFrontmatter.guideLinks ?? [], description: String(description),
    slug: publishedRoutes.get(entry.id)!, section: sectionFor(entry.id),
  };
}

export async function readExampleListings() {
  const listings = new Map<string, { description: string; requirements: string }>();
  for (const project of packageExamples) {
    const source = project.path + '/README.md';
    const guide = await getEntry('docs', source);
    if (!guide) throw new Error(`Missing example guide: ${source}`);
    const { remarkPluginFrontmatter } = await render(guide);
    const programs = remarkPluginFrontmatter.programs ?? {};
    for (const entry of project.entrypoints) {
      const url = exampleUrl(project.path + '/' + entry.path)!;
      const row = programs[url];
      if (!row?.description || !row.requirements) {
        throw new Error(`${source}: expected prerequisites and an outcome for ${entry.path}`);
      }
      listings.set(url, row);
    }
  }
  return exampleFiles.map(file => ({ ...file, ...listings.get(file.url) }));
}
