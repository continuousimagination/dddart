import { rank, type SearchEntry } from '../lib/search';

const menu = document.querySelector<HTMLButtonElement>('.mobile-toggle');
const navigation = document.querySelector('#site-navigation');
menu?.addEventListener('click', () => {
  const open = menu.getAttribute('aria-expanded') !== 'true';
  menu.setAttribute('aria-expanded', String(open));
  navigation?.classList.toggle('is-open', open);
});

document.querySelectorAll<HTMLPreElement>('pre').forEach(pre => {
  const code = pre.querySelector('code');
  if (!code) return;
  const wrapper = document.createElement('div');
  wrapper.className = 'code-block';
  pre.before(wrapper);
  wrapper.append(pre);
  pre.tabIndex = 0;
  const button = document.createElement('button');
  button.className = 'copy-code';
  button.textContent = 'Copy';
  const wrap = document.createElement('button');
  wrap.className = 'wrap-code';
  wrap.textContent = 'Wrap';
  wrap.setAttribute('aria-pressed', 'false');
  wrap.addEventListener('click', () => {
    wrap.setAttribute('aria-pressed', String(pre.classList.toggle('wrapped')));
  });
  const actions = document.createElement('div');
  actions.className = 'code-actions';
  actions.append(wrap, button);
  button.setAttribute('aria-live', 'polite');
  wrapper.append(actions);
  button.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(code.textContent ?? '');
      button.textContent = 'Copied!';
    } catch {
      button.textContent = 'Select to copy';
      const selection = window.getSelection();
      const range = document.createRange();
      range.selectNodeContents(code);
      selection?.removeAllRanges();
      selection?.addRange(range);
    }
    window.setTimeout(() => { button.textContent = 'Copy'; }, 2200);
  });
});

document.querySelectorAll<HTMLTableElement>('.prose table').forEach((table,i) => {
  const wrapper = document.createElement('div');
  wrapper.className = 'table-wrap';
  const heading = [...document.querySelectorAll('article h2, article h3')]
    .filter(h => h.compareDocumentPosition(table) & Node.DOCUMENT_POSITION_FOLLOWING).at(-1);
  table.setAttribute('aria-label', (heading?.textContent ?? 'Comparison') + ' · Table ' + (i+1));
  const labels = [...table.querySelectorAll('th')].map(th => th.textContent?.trim() ?? '');
  table.querySelectorAll('td').forEach(td => td.dataset.label = labels[td.cellIndex]);
  table.before(wrapper);
  wrapper.append(table);
});

const tabs = Array.from(document.querySelectorAll<HTMLButtonElement>('[data-code-tab]'));
function selectTab(tab: HTMLButtonElement) {
  tabs.forEach(item => {
    const active = item === tab;
    item.setAttribute('aria-selected', String(active));
    item.tabIndex = active ? 0 : -1;
    const panel = document.getElementById(item.getAttribute('aria-controls') ?? '');
    if (panel) panel.hidden = !active;
  });
}
tabs.forEach((tab, index) => {
  tab.addEventListener('click', () => selectTab(tab));
  tab.addEventListener('keydown', event => {
    let target = index;
    if (event.key === 'ArrowRight') target = (index + 1) % tabs.length;
    else if (event.key === 'ArrowLeft') target = (index - 1 + tabs.length) % tabs.length;
    else if (event.key === 'Home') target = 0;
    else if (event.key === 'End') target = tabs.length - 1;
    else return;
    event.preventDefault(); selectTab(tabs[target]); tabs[target].focus();
  });
});

const dialog = document.querySelector<HTMLDialogElement>('.search-dialog')!;
const input = document.querySelector<HTMLInputElement>('#docs-search')!;
const results = document.querySelector<HTMLUListElement>('.search-results')!;
const status = document.querySelector<HTMLElement>('.search-status')!;
let index: SearchEntry[] = [];
let loading: Promise<void> | undefined;
let selected = -1;
let previousFocus: HTMLElement | null = null;

const more = dialog.querySelector<HTMLButtonElement>('.more-results')!;
const shortcut = document.querySelector<HTMLElement>('.search-trigger kbd')!;
if (/Mac|iPhone|iPad/.test(navigator.platform)) shortcut.dataset.key = '⌘ K';

function search(all = false) {
  results.replaceChildren();
  selected = -1;
  more.hidden = true;
  if (!input.value.trim()) { status.textContent = 'Type to search the documentation.'; return; }
  const matches = rank(index, input.value);
  const limit = 8;
  more.hidden = all || matches.length <= limit;
  status.textContent = !matches.length ? 'No matches. Try “repository”, “events”, or “install”.'
    : (more.hidden ? matches.length : 'Showing 8 of ' + matches.length) + ' matching ' + (matches.length === 1 ? 'page' : 'pages');
  const visible = all ? matches : matches.slice(0, limit);
  // Keep the strongest result first, even for an exact filename or package name.
  for (const group of new Set(visible.map(item => item.group))) {
    const groupTitle = document.createElement('li');
    groupTitle.className = 'result-group';
    groupTitle.textContent = group;
    results.append(groupTitle);
    for (const item of visible.filter(item => item.group === group)) {
      const li = document.createElement('li');
      const a = document.createElement('a');
      a.href = item.url;
      const title = document.createElement('strong');
      title.textContent = item.title;
      const description = document.createElement('span');
      description.textContent = item.description;
      const section = document.createElement('small');
      section.textContent = item.section;
      a.append(section, title, description);
      li.append(a);
      results.append(li);
    }
  }
  results.scrollTop = 0;
}
more.addEventListener('click', () => { search(true); input.focus(); });
results.addEventListener('click', e => {
  if ((e.target as Element).closest('a')) dialog.close();
});

async function openSearch() {
  previousFocus = document.activeElement as HTMLElement;
  if (menu?.getAttribute('aria-expanded') === 'true') menu.click();
  if (!dialog.open) dialog.showModal();
  input.focus();
  if (!loading) {
    status.textContent = 'Loading documentation…';
    loading = fetch(dialog.dataset.searchIndex!).then(async response => {
      if (!response.ok) throw new Error('Search unavailable');
      index = await response.json();
    }).catch(() => {
      loading = undefined;
      status.textContent = 'Search could not load. Use the documentation navigation, or try again.';
    });
  }
  await loading;
  if (index.length) search();
}
document.querySelectorAll('[data-search-open]').forEach(button => button.addEventListener('click', openSearch));
dialog.addEventListener('close', () => {
  const fallback = [...document.querySelectorAll<HTMLElement>('[data-search-open]')].find(el => el.offsetWidth);
  (previousFocus && previousFocus !== document.body && previousFocus.isConnected ? previousFocus : fallback)?.focus({ preventScroll: true });
});
dialog.addEventListener('click', event => {
  const bounds = dialog.getBoundingClientRect();
  if (event.target === dialog && (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom)) dialog.close();
});
input.addEventListener('input', () => search());
dialog.querySelector('form')?.addEventListener('submit', event => {
  // Enter in the search field opens the selected result; the close button submits normally.
  if ((event as SubmitEvent).submitter) return;
  event.preventDefault();
  const links = results.querySelectorAll<HTMLAnchorElement>('a');
  if (links.length) links[Math.max(0, selected)].click();
});
input.addEventListener('keydown', event => {
  const links = Array.from(results.querySelectorAll<HTMLAnchorElement>('a'));
  if (event.key === 'Enter') {
    event.preventDefault();
    if (links.length) links[Math.max(0, selected)].click();
  }
  if (!['ArrowDown', 'ArrowUp'].includes(event.key) || !links.length) return;
  event.preventDefault();
  selected = event.key === 'ArrowDown' ? (selected + 1) % links.length
    : selected <= 0 ? links.length - 1 : selected - 1;
  const active = links[selected];
  status.textContent = `${selected + 1} of ${links.length} · ${active.querySelector('strong')?.textContent} · ${active.querySelector('small')?.textContent}`;
  links.forEach((link, i) => { link.dataset.selected = String(i === selected); });
  links[selected].scrollIntoView({ block: 'nearest' });
});
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && dialog.open) {
    event.preventDefault();
    dialog.close();
    return;
  }
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
    event.preventDefault(); dialog.open ? dialog.close() : openSearch();
  }
  if (event.key === 'Escape' && menu?.getAttribute('aria-expanded') === 'true') {
    menu.setAttribute('aria-expanded', 'false'); navigation?.classList.remove('is-open'); menu.focus();
  }
});
