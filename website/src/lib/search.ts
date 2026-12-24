type Section = { name: string; id: string; aliases?: string[] };
export type SearchEntry = {
  title: string; heading?: string; description: string; section: string; url: string; text: string;
  aliases?: string[]; terms?: string[]; sections?: Section[];
  group: 'Guides' | 'Packages' | 'Files' | 'Contributors';
};

export function rank(entries: SearchEntry[], query: string) {
  const term = query.toLowerCase().trim().replace(/\s+/g, ' ');
  const words = term.split(' ');
  return entries.flatMap(entry => {
    const title = entry.title.toLowerCase();
    const heading = entry.heading?.toLowerCase();
    const labels = [title, heading, ...entry.aliases ?? []].join(' ');
    const terms = entry.terms?.join(' ').toLowerCase() ?? '';
    const summary = (entry.description + ' ' + entry.section).toLowerCase();
    const body = entry.text.toLowerCase();
    const exact = entry.sections?.find(s => s.name.toLowerCase() === term || s.aliases?.includes(term));
    const part = exact ?? entry.sections?.find(s => words.every(w => s.name.toLowerCase().includes(w)));
    const full = title === term || heading === term || entry.aliases?.includes(term);
    let score = 0;
    for (const word of words) {
      if (labels.includes(word)) score += 12;
      else if (part) score += 8;
      else if (terms.includes(word)) score += 6;
      else if (summary.includes(word)) score += 4;
      else if (body.includes(word)) score++;
      else return [];
    }
    if (full) score += 200;
    else if (exact) score += 120;
    else if (title.endsWith('/' + term)) score += 90;
    if (entry.group === 'Guides') score += 9;
    if (entry.group === 'Packages') score += 4;
    if (entry.group === 'Contributors') score -= 25;
    const jump = !full && (exact || (words.length > 1 && part));
    return [{ ...entry, score, url: entry.url + (jump ? '#' + jump.id : ''),
      title: jump ? entry.title + ' › ' + jump.name : entry.title }];
  }).sort((a,b) => b.score - a.score);
}
