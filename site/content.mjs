// What the site renders from the repository: the reviewed Library index, the docs, the changelog and the version.
//
// Read from CONTENT_DIR, laid out like the repository (library/index.json, docs/*.md, CHANGELOG.md). deploy.sh copies
// these to the server with a dates.json made from git history; in a checkout the repository itself is used.
// The reviewed index is also fetched from GitHub every 10 minutes when a URL is given, and the newer of the two wins,
// so an entry merged on GitHub shows up without a deploy.

import { readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { renderMarkdown, esc } from './markdown.mjs';

export const REPO = 'https://github.com/enmerasoftware/enterm';
export const INDEX_URL = 'https://raw.githubusercontent.com/enmerasoftware/enterm/main/library/index.json';

/** The docs the site shows, in menu order. phone.md and the maintainer notes stay on GitHub. */
export const DOCS = ['race', 'timeline', 'library', 'design-check', 'mcp', 'faq', 'troubleshooting', 'architecture'];

// The iPhone app is not announced yet, so the site's copy of the docs leaves it out: these phrases are reworded
// first, then sections whose heading is about the phone and blocks (a paragraph, a list item with what is under
// it, a table row) that still mention it are dropped, and headings left with nothing under them go too.
const REWORD = [
  [/, also from the phone/g, ''],
  [/ on Mac and iPhone/g, ' on the Mac'],
  [/Cleaner Mac and iPhone screens/g, 'Cleaner screens'],
  [/ \(they feed the replay and the phone's list\)/g, ' (they feed the replay)'],
  [/ and the phone's list/g, ''],
  [/, dropping, phone control and limitations/g, ', dropping and limitations'],
  [/, races, MCP tools and the phone/g, ', races and MCP tools'],
  [/, on the Mac and the iPhone\./g, ', on the Mac.'],
  [/Approvals in Enterm and on the phone/g, 'Approvals in Enterm'],
  [/\| app, phone \|/g, '| app |'],
  [/\| app \(some from phone\) \|/g, '| app |'],
  [/ and compiled into the iPhone app/g, ''],
  [/; on the phone it applies immediately/g, ''],
  [/, on the phone at once/g, ''],
  [/ Paired phones keep working while the window is closed; if a phone needs something only the window can do, the service opens the app in the background\./g, ''],
  [/ A paired phone shows "Computer Asleep" instead of "No Connection"\./g, ''],
  [/ and goes to paired phones as an encrypted notification/g, ''],
  [/, route them to your phone,/g, ','],
  [/; the iPhone app uses the same table\./g, '.'],
  [/ and paired phones \(`PhoneCenter\.swift`\)/g, ''],
  [/ Ignored when it comes from a phone: only the Mac window sizes a session\./g, ' Only the Mac window sizes a session.'],
  [/ and send it to paired phones\./g, '.'],
  [/, and the generic notification text the relay sends to Apple\./g, '.'],
  [/ The iPhone app targets iOS 17 and iPhone only\./g, ''],
  [/ The relay link waits on the network with no keep-alive of its own\./g, ''],
  [/ next to the phone relay/g, ''],
  [/, \[relay\/README\.md\]\(\.\.\/relay\/README\.md\) \(relay server, Turkish\)/g, ''],
];
const PHONE = /\b(i?phones?|iOS 17|relay|APNs|Face ID|Live Activity|PhoneCenter|PhoneBridge|phone\.md|enterm-ios|EntermNotify|EntermWidgets|Pair Phone|pairing)\b/i;
const KEEP = /phone width|phone-width/i;
const ITEM = /^(\s*)([-*+]|\d+[.)])\s/;

/** Markdown without the phone: reworded, then phone sections and blocks dropped. Code blocks are left alone. */
export function withoutPhone(md) {
  let text = md;
  for (const [re, to] of REWORD) text = text.replace(re, to);
  const lines = text.split('\n');
  // Group lines into blocks: a heading, a code fence, a table row, a list item with its indented lines, a paragraph.
  const blocks = [];
  for (let i = 0; i < lines.length;) {
    const line = lines[i];
    const start = i++;
    if (/^\s*(```|~~~)/.test(line)) {
      while (i < lines.length && !/^\s*(```|~~~)/.test(lines[i])) i++;
      i++;
      blocks.push({ lines: lines.slice(start, i), code: true });
      continue;
    }
    const item = line.match(ITEM);
    if (item) {
      while (i < lines.length && lines[i].trim() && (lines[i].search(/\S/) > item[1].length) ) i++;
    } else if (line.trim() && !/^\s*[#|]/.test(line)) {
      while (i < lines.length && lines[i].trim() && !ITEM.test(lines[i]) && !/^\s*([#|]|```|~~~)/.test(lines[i])) i++;
    }
    const h = line.match(/^(#{1,6})\s/);
    blocks.push({ lines: lines.slice(start, i), level: h ? h[1].length : 0 });
  }
  const kept = [];
  let skip = 0; // level of the heading whose section is being dropped
  for (const b of blocks) {
    if (b.level) {
      if (skip && b.level > skip) continue;
      skip = 0;
      if (PHONE.test(b.lines[0])) { skip = b.level; continue; }
    }
    if (skip) continue;
    const body = b.lines.join('\n');
    if (!b.code && !b.level && PHONE.test(body) && !KEEP.test(body)) continue;
    kept.push(b);
  }
  // A heading with nothing under it before the next heading of its level or higher goes too.
  const out = kept.filter((b, k) => {
    if (!b.level) return true;
    for (let j = k + 1; j < kept.length; j++) {
      if (kept[j].level && kept[j].level <= b.level) return false;
      if (kept[j].level || kept[j].lines.some((l) => l.trim())) return true;
    }
    return false;
  });
  return out.map((b) => b.lines.join('\n')).join('\n').replace(/\n{3,}/g, '\n\n');
}

function readText(file) {
  try { return readFileSync(file, 'utf8'); } catch { return null; }
}

function mtime(file) {
  try { return statSync(file).mtimeMs; } catch { return 0; }
}

const isoDay = (ms) => new Date(ms).toISOString().slice(0, 10);

/** A reviewed entry as the site may show it, or null. */
function cleanItem(raw) {
  if (!raw || typeof raw !== 'object' || !['prompt', 'race', 'skill'].includes(raw.kind)) return null;
  const str = (v, max) => (typeof v === 'string' ? v.slice(0, max) : '');
  const id = str(raw.id, 80);
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(id) || !str(raw.title, 200)) return null;
  const list = (v, re) => (Array.isArray(v) ? v.filter((x) => typeof x === 'string' && re.test(x)).slice(0, 12) : []);
  const skill = raw.skill && typeof raw.skill === 'object' && /^[A-Za-z0-9-]+\/[A-Za-z0-9._-]+$/.test(str(raw.skill.repo, 200))
    && /^[A-Za-z0-9_\/.-]*$/.test(str(raw.skill.path, 200)) && !str(raw.skill.path, 200).includes('..')
    ? { repo: raw.skill.repo, path: str(raw.skill.path, 200), ref: /^[A-Za-z0-9._\/-]+$/.test(str(raw.skill.ref, 100)) ? raw.skill.ref : 'main' } : null;
  const path = str(raw.path, 200);
  return {
    id, kind: raw.kind, title: str(raw.title, 200), summary: str(raw.summary, 400),
    title_tr: str(raw.title_tr, 200), summary_tr: str(raw.summary_tr, 400),
    text: str(raw.text, 50000), test: str(raw.test, 300) || null,
    programs: list(raw.programs, /^[a-z0-9-]{1,40}$/), tags: list(raw.tags, /^[a-z0-9-]{1,40}$/),
    author: str(raw.author, 100) || 'enmerasoftware',
    path: /^[A-Za-z0-9_\/.-]+$/.test(path) && !path.includes('..') ? path : null, skill,
  };
}

export class Content {
  constructor({ dir, indexURL = null, ttl = 10 * 60_000, onChange = () => {}, fetchImpl = globalThis.fetch } = {}) {
    this.dir = dir;
    this.indexURL = indexURL;
    this.ttl = ttl;
    this.onChange = onChange;
    this.fetch = fetchImpl;
    this.local = { mtime: -1, index: null };
    this.remote = { at: 0, index: null, busy: false };
    this.cache = new Map();
  }

  file(...parts) { return join(this.dir, ...parts); }

  /** dates.json from deploy.sh: { "<repo path>": { created, modified } }. */
  dates() {
    return this.memo('dates', [this.file('dates.json')], () => {
      try { return JSON.parse(readText(this.file('dates.json')) ?? '{}'); } catch { return {}; }
    });
  }

  /** The day a repository file last changed, from dates.json or the file's own time. */
  modified(repoPath) {
    const d = this.dates()[repoPath];
    if (d?.modified) return d.modified;
    const t = mtime(this.file(repoPath));
    return t ? isoDay(t) : null;
  }

  created(repoPath) { return this.dates()[repoPath]?.created ?? null; }

  memo(key, files, make) {
    const stamp = files.map(mtime).join(':');
    const hit = this.cache.get(key);
    if (hit && hit.stamp === stamp) return hit.value;
    const value = make();
    this.cache.set(key, { stamp, value });
    return value;
  }

  parseIndex(json) {
    if (!json || !Array.isArray(json.items)) return null;
    const seen = new Set();
    const items = json.items.map(cleanItem).filter((i) => i && !seen.has(i.id) && seen.add(i.id));
    return items.length ? { generated: typeof json.generated === 'string' ? json.generated : '', items } : null;
  }

  /** The reviewed Library: { generated, items }. Never throws; an empty list when nothing could be read. */
  library() {
    const file = this.file('library', 'index.json');
    const t = mtime(file);
    if (t !== this.local.mtime) {
      this.local.mtime = t;
      try { this.local.index = this.parseIndex(JSON.parse(readText(file))); } catch { this.local.index = null; }
    }
    this.refresh();
    const a = this.local.index, b = this.remote.index;
    return (b && (!a || b.generated > a.generated) ? b : a) ?? { generated: '', items: [] };
  }

  refresh() {
    if (!this.indexURL || !this.fetch || this.remote.busy || Date.now() - this.remote.at < this.ttl) return;
    this.remote.busy = true;
    this.remote.at = Date.now();
    const before = this.remote.index?.generated;
    this.fetch(this.indexURL, { signal: AbortSignal.timeout(8000) })
      .then((r) => (r.ok ? r.json() : null))
      .then((json) => {
        const index = this.parseIndex(json);
        if (index) {
          this.remote.index = index;
          if (index.generated !== before) this.onChange();
        }
      })
      .catch(() => {})
      .finally(() => { this.remote.busy = false; });
  }

  /** The latest released version: the first "## [x.y.z]" in CHANGELOG.md, else Version.swift. */
  version() {
    const log = readText(this.file('CHANGELOG.md')) ?? '';
    const m = log.match(/^## \[(\d+\.\d+\.\d+[\w.-]*)\]/m);
    if (m) return m[1];
    const swift = readText(this.file('Sources', 'EntermCore', 'Version.swift')) ?? '';
    return swift.match(/current = "([^"]+)"/)?.[1] ?? null;
  }

  /** Where a link in a repository file at `from` (e.g. "docs/race.md") should go on the site. */
  static rewrite(href, from) {
    if (/^(https?:|mailto:|#)/.test(href)) return href;
    const [pathPart, hash = ''] = href.split('#');
    const base = from.split('/').slice(0, -1);
    for (const seg of pathPart.split('/')) {
      if (seg === '..') base.pop();
      else if (seg && seg !== '.') base.push(seg);
    }
    const target = base.join('/');
    const anchor = hash ? `#${hash}` : '';
    const doc = target.match(/^docs\/([a-z-]+)\.md$/);
    if (doc && DOCS.includes(doc[1])) return `/docs/${doc[1]}${anchor}`;
    if (doc && doc[1] === 'README') return `/docs${anchor}`;
    if (doc && doc[1] === 'phone') return null;
    if (target === 'CHANGELOG.md') return `/changelog${anchor}`;
    if (!target) return `${REPO}${anchor}`;
    return `${REPO}/${/\.[A-Za-z0-9]+$/.test(target) ? 'blob' : 'tree'}/main/${target}${anchor}`;
  }

  /** A doc page: { slug, title, html, description, modified } or null. */
  doc(slug) {
    if (!DOCS.includes(slug)) return null;
    const file = this.file('docs', `${slug}.md`);
    return this.memo(`doc:${slug}`, [file], () => {
      const md = readText(file);
      if (md == null) return null;
      const r = renderMarkdown(withoutPhone(md), { link: (h) => Content.rewrite(h, `docs/${slug}.md`) });
      const firstPara = r.html.match(/<p>([\s\S]*?)<\/p>/);
      const description = firstPara ? firstPara[1].replace(/<[^>]+>/g, '').replace(/&#39;/g, "'").replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim() : '';
      return { slug, title: r.title ?? slug, html: r.html, description, modified: this.modified(`docs/${slug}.md`), headings: r.headings };
    });
  }

  /** One line per doc for the docs index, from docs/README.md's table. */
  docSummaries() {
    const file = this.file('docs', 'README.md');
    return this.memo('docs-index', [file, ...DOCS.map((d) => this.file('docs', `${d}.md`))], () => {
      const md = withoutPhone(readText(file) ?? '');
      const map = {};
      for (const m of md.matchAll(/^\|\s*\[[^\]]+\]\(([a-z-]+)\.md\)\s*\|\s*(.+?)\s*\|\s*$/gm)) map[m[1]] = m[2];
      return DOCS.map((slug) => {
        const d = this.doc(slug);
        if (!d) return null;
        const summary = map[slug] ? renderMarkdown(map[slug], { link: (h) => Content.rewrite(h, 'docs/README.md') }).html.replace(/^<p>|<\/p>$/g, '') : esc(d.description);
        return { slug, title: d.title, summary, modified: d.modified };
      }).filter(Boolean);
    });
  }

  /** The changelog: { html, modified } or null. Its own "# Changelog" heading is left to the page. */
  changelog() {
    const file = this.file('CHANGELOG.md');
    return this.memo('changelog', [file], () => {
      const md = readText(file);
      if (md == null) return null;
      const body = withoutPhone(md).replace(/^# .*\n/, '');
      const r = renderMarkdown(body, { link: (h) => Content.rewrite(h, 'CHANGELOG.md') });
      return { html: r.html, modified: this.modified('CHANGELOG.md') };
    });
  }
}

