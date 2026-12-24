// Builds the site's pages on the server, in English at /… and in Turkish at /tr/….
//
// The page templates in pages/ are written in English; elements marked data-i18n="key" (their content) and
// data-i18n-attr="attr:key" (an attribute) take their Turkish text from i18n/tr.json, the same table the browser
// gets as /js/tr.js. Item text from the Library and race shares is always escaped.

import { readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { createHash } from 'node:crypto';
import { esc } from './markdown.mjs';
import { DOCS, REPO } from './content.mjs';

export const PROGRAM_NAMES = { claude: 'Claude Code', codex: 'Codex', gemini: 'Gemini', opencode: 'opencode', copilot: 'GitHub Copilot', cursor: 'Cursor', agy: 'Antigravity', grok: 'Grok' };
export const RELEASES = `${REPO}/releases/latest`;
const LANGS = ['en', 'tr'];
const LOCALIZED = new Set(['', 'library', 'privacy', 'support', 'download', 'race']); // first path segments that have a /tr/ copy
const CC_BY = 'https://creativecommons.org/licenses/by/4.0/';

// English titles and descriptions; the Turkish ones are meta_<page>_title and meta_<page>_desc in tr.json.
const META = {
  home: ['Enterm: race AI coding agents on one task, on your Mac',
    'Give Claude Code, Codex and Gemini the same task, see whose work passes your tests, and replay what each one did. Free, open-source native macOS app.'],
  library: ['Enterm Library: prompts and race tasks for AI agents',
    'Reviewed and community prompts, race tasks and skill packs for Claude Code, Codex, Gemini and other coding agents. Copy them here or run them in Enterm.'],
  privacy: ['Privacy · Enterm',
    'What the Enterm website, the Library server, shared race results and the relay keep and what they do not, and how to turn visit statistics off.'],
  support: ['Support · Enterm',
    'Help with Enterm: pairing your iPhone with your Mac, connection and notification problems, the Enterm Pro subscription, and how to write to us.'],
  download: ['Download Enterm for Mac: DMG or Homebrew',
    'Install Enterm, the free open-source canvas for AI coding agents, from a signed DMG or with Homebrew. Needs macOS 14 or later on Apple silicon; updates itself.'],
  docs: ['Enterm documentation',
    'How Enterm works: races, the timeline replay, the Library, Design Check, the MCP bridge for agents, the architecture, common questions and troubleshooting.'],
  changelog: ['Enterm changelog: what is new in each version',
    'Every notable change to Enterm, the macOS canvas for AI coding agents: new features, fixes and security notes for each release, newest first, with downloads.'],
  notfound: ['Not found · Enterm', 'This page does not exist. The link may be old, or the address has a typo. Go to the Enterm home page, the Library or the docs.'],
};

/** Folds text for search the same way the browser does: Turkish dotless i, accents and case. */
export function fold(s) {
  return String(s).replace(/ı/g, 'i').replace(/İ/g, 'i').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
}

/** Cuts text to at most `max` characters at a word boundary. */
export function clip(text, max) {
  const s = String(text).replace(/\s+/g, ' ').trim();
  if (s.length <= max) return s;
  const cut = s.slice(0, max - 1);
  const at = cut.lastIndexOf(' ');
  return `${(at > max * 0.6 ? cut.slice(0, at) : cut).replace(/[\s,;:.·-]+$/, '')}…`;
}

/** A description of 120 to 160 characters: the text, followed by the padding sentences while short, clipped when long. */
export function fitDescription(text, ...pads) {
  let s = String(text).replace(/\s+/g, ' ').trim();
  for (const pad of pads) {
    if (s.length >= 120 || !pad) break;
    s = `${s}${/[.!?…]$/.test(s) ? '' : '.'} ${pad}`;
  }
  return clip(s, 160);
}

/** "4:05" for 245 seconds, "1:02:03" past an hour. */
export function clock(seconds) {
  if (typeof seconds !== 'number' || !isFinite(seconds) || seconds < 0) return '–';
  const s = Math.round(seconds);
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
  return h ? `${h}:${String(m).padStart(2, '0')}:${String(r).padStart(2, '0')}` : `${m}:${String(r).padStart(2, '0')}`;
}

const json = (v) => JSON.stringify(v).replace(/</g, '\\u003c').replace(/>/g, '\\u003e').replace(/&/g, '\\u0026').replace(/\u2028/g, '\\u2028').replace(/\u2029/g, '\\u2029');

/** Fills {{name}} once, left to right, so inserted text is never scanned again. */
function fill(template, vars) {
  return template.replace(/\{\{(\w+)\}\}/g, (m, k) => (k in vars ? String(vars[k] ?? '') : m));
}

/** Puts the Turkish text into data-i18n elements and data-i18n-attr attributes. */
export function translate(html, dict) {
  const tag = /<([a-zA-Z][a-zA-Z0-9-]*)(\s[^<>]*?\sdata-i18n(?:-attr)?="[^"]*"[^<>]*|\sdata-i18n(?:-attr)?="[^"]*"[^<>]*)>/g;
  let out = '', last = 0, m;
  while ((m = tag.exec(html))) {
    const name = m[1].toLowerCase();
    let open = m[0];
    const attrs = open.match(/\sdata-i18n-attr="([^"]*)"/);
    if (attrs) {
      for (const pair of attrs[1].split(',')) {
        const [attr, key] = pair.split(':').map((x) => x.trim());
        if (!attr || dict[key] == null) continue;
        const value = String(dict[key]).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');
        const re = new RegExp(`(\\s${attr}=)"[^"]*"`);
        open = re.test(open) ? open.replace(re, `$1"${value}"`) : open.replace(/\s*\/?>$/, ` ${attr}="${value}">`);
      }
    }
    out += html.slice(last, m.index) + open;
    last = m.index + m[0].length;
    const key = open.match(/\sdata-i18n="([^"]*)"/)?.[1];
    if (key != null && dict[key] != null) {
      // find the matching close tag
      const scan = new RegExp(`<(/?)${name}(?=[\\s>/])[^>]*>`, 'gi');
      scan.lastIndex = last;
      let depth = 1, c;
      while ((c = scan.exec(html))) {
        depth += c[1] ? -1 : 1;
        if (depth === 0) break;
      }
      if (c) {
        out += dict[key] + c[0];
        last = c.index + c[0].length;
        tag.lastIndex = last;
      }
    }
  }
  return out + html.slice(last);
}

/** The site path for a page in a language: "/library" → "/tr/library", "/" → "/tr/". */
export function urlFor(lang, path) {
  if (lang !== 'tr') return path;
  return path === '/' ? '/tr/' : `/tr${path}`;
}

/** Sends root-relative links and forms of a Turkish page to the Turkish pages where they exist. */
function localize(html, lang) {
  if (lang !== 'tr') return html;
  const to = (href) => {
    const seg = href.slice(1).split(/[/?#]/)[0];
    if (!LOCALIZED.has(seg) || /^\/race\/[^/]+\.png/.test(href)) return href;
    if (href === '/' || /^\/[?#]/.test(href)) return `/tr/${href.slice(1)}`;
    return `/tr${href}`;
  };
  // The language switch (hreflang) already points where it should.
  return html.replace(/<(a|form)\b[^>]*>/g, (tag) => (tag.includes(' hreflang=') ? tag
    : tag.replace(/(\s(?:href|action)=")(\/[^"]*)"/, (m, a, href) => `${a}${to(href)}"`)));
}

export function createRenderer({ base, pagesDir, publicDir, trFile, content }) {
  const files = new Map();
  const read = (file) => {
    let t = 0;
    try { t = statSync(file).mtimeMs; } catch {}
    const hit = files.get(file);
    if (hit && hit.t === t) return hit.text;
    const text = readFileSync(file, 'utf8');
    files.set(file, { t, text });
    return text;
  };
  const tr = () => {
    const raw = read(trFile);
    const hit = files.get(`${trFile}#json`);
    if (hit && hit.raw === raw) return hit.value;
    const value = JSON.parse(raw);
    files.set(`${trFile}#json`, { raw, value });
    return value;
  };
  const page = (name) => read(join(pagesDir, `${name}.html`));
  const t = (lang, key, en) => (lang === 'tr' && tr()[key] != null ? tr()[key] : en);
  const tt = (lang, key, en) => esc(t(lang, key, en)); // for attributes and plain-text spots
  const abs = (path) => base + path;
  const hashes = new Map();
  const assetHash = (path) => {
    if (path === '/js/tr.js') return createHash('sha1').update(trScript()).digest('hex').slice(0, 10);
    const file = join(publicDir, path);
    let t = 0;
    try { t = statSync(file).mtimeMs; } catch { return null; }
    const hit = hashes.get(file);
    if (hit && hit.t === t) return hit.h;
    const h = createHash('sha1').update(readFileSync(file)).digest('hex').slice(0, 10);
    hashes.set(file, { t, h });
    return h;
  };
  const dateFmt = (lang, iso) => {
    const d = new Date(iso);
    if (isNaN(d)) return '';
    return new Intl.DateTimeFormat(lang === 'tr' ? 'tr-TR' : 'en-GB', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' }).format(d);
  };

  function trScript() {
    return `/* Enterm site: Turkish strings for the browser, from i18n/tr.json. */\nwindow.ENTERM_TR = ${json(tr())};\n`;
  }

  function meta(lang, key) {
    const [title, desc] = META[key];
    return { title: t(lang, `meta_${key}_title`, title), description: t(lang, `meta_${key}_desc`, desc) };
  }

  function head({ lang, path, langs = LANGS, title, description, type = 'website', image, robots, jsonld = [], canonical = true }) {
    const img = image ?? { url: abs('/img/og.png?v=3'), width: 1280, height: 640, alt: t(lang, 'og_alt', 'Enterm: a canvas of terminal boxes running AI coding agents') };
    const url = abs(urlFor(lang, path));
    const out = [
      `<title>${esc(title)}</title>`,
      `<meta name="description" content="${esc(description)}">`,
    ];
    if (robots) out.push(`<meta name="robots" content="${esc(robots)}">`);
    if (canonical) out.push(`<link rel="canonical" href="${esc(url)}">`);
    if (langs.length > 1 && canonical) {
      for (const l of langs) out.push(`<link rel="alternate" hreflang="${l}" href="${esc(abs(urlFor(l, path)))}">`);
      out.push(`<link rel="alternate" hreflang="x-default" href="${esc(abs(urlFor('en', path)))}">`);
    }
    out.push(
      `<meta property="og:type" content="${type}">`,
      '<meta property="og:site_name" content="Enterm">',
      `<meta property="og:title" content="${esc(title)}">`,
      `<meta property="og:description" content="${esc(description)}">`,
      `<meta property="og:url" content="${esc(url)}">`,
      `<meta property="og:image" content="${esc(img.url)}">`,
    );
    if (img.width) out.push(`<meta property="og:image:width" content="${img.width}">`, `<meta property="og:image:height" content="${img.height}">`);
    out.push(`<meta property="og:image:alt" content="${esc(img.alt)}">`, `<meta property="og:locale" content="${lang === 'tr' ? 'tr_TR' : 'en_US'}">`);
    if (langs.length > 1) out.push(`<meta property="og:locale:alternate" content="${lang === 'tr' ? 'en_US' : 'tr_TR'}">`);
    out.push(
      '<meta name="twitter:card" content="summary_large_image">',
      `<meta name="twitter:title" content="${esc(title)}">`,
      `<meta name="twitter:description" content="${esc(description)}">`,
      `<meta name="twitter:image" content="${esc(img.url)}">`,
      `<meta name="twitter:image:alt" content="${esc(img.alt)}">`,
    );
    for (const data of jsonld) out.push(`<script type="application/ld+json">${json(data)}</script>`);
    return out.join('\n');
  }

  function breadcrumbs(lang, trail) {
    return {
      '@context': 'https://schema.org', '@type': 'BreadcrumbList',
      itemListElement: trail.map(([name, path], i) => ({ '@type': 'ListItem', position: i + 1, name, item: abs(urlFor(lang, path)) })),
    };
  }

  /** The whole page around `main`. */
  function layout({ lang, path, langs = LANGS, nav = null, css = [], js = [], main, headParts }) {
    const dict = lang === 'tr' ? tr() : null;
    const body = dict ? translate(main, dict) : main;
    const hasTr = langs.includes('tr');
    let html = fill(page('layout'), {
      lang,
      head: typeof headParts === 'function' ? headParts(body) : headParts,
      css: css.map((c) => `<link rel="stylesheet" href="/css/${c}.css">`).join('\n'),
      scripts: [...(lang === 'tr' ? ['tr'] : []), 'site', ...js].map((s) => `<script src="/js/${s}.js" defer></script>`).join('\n'),
      main: body,
      href_en: esc(urlFor('en', path)),
      href_tr: esc(hasTr ? urlFor('tr', path) : '/tr/'),
      current_en: lang === 'en' ? ' aria-current="true"' : '',
      current_tr: lang === 'tr' ? ' aria-current="true"' : '',
    });
    if (dict) html = translate(html, dict);
    html = localize(html, lang);
    if (nav) html = html.replace(`data-nav="${nav}"`, `data-nav="${nav}" aria-current="page"`);
    return html.replace(/(\s(?:href|src)=")(\/(?:css|js)\/[\w.-]+\.(?:css|js))"/g, (m, a, p) => {
      const h = assetHash(p);
      return h ? `${a}${p}?v=${h}"` : m;
    });
  }

  // ---------- static pages ----------

  function home(lang, { version, counts }) {
    const { title, description } = meta(lang, 'home');
    const libCount = counts && counts.all
      ? t(lang, 'lib_count', '{n} reviewed items today: {p} prompts, {r} race tasks, {s} skill packs.')
        .replace('{n}', counts.all).replace('{p}', counts.prompt).replace('{r}', counts.race).replace('{s}', counts.skill)
      : '';
    const main = fill(page('home'), { version: esc(version ?? ''), lib_count: esc(libCount) });
    return layout({
      lang, path: '/', css: ['home'], js: ['home'], main,
      headParts: (body) => {
        const faq = [...body.matchAll(/<details[^>]*><summary[^>]*>([\s\S]*?)<\/summary><p[^>]*>([\s\S]*?)<\/p><\/details>/g)]
          .map(([, q, a]) => ({ '@type': 'Question', name: plainText(q), acceptedAnswer: { '@type': 'Answer', text: plainText(a) } }));
        const app = {
          '@context': 'https://schema.org', '@type': 'SoftwareApplication', name: 'Enterm',
          description, url: abs(urlFor(lang, '/')), image: abs('/img/icon.png'), screenshot: abs('/img/race.webp'),
          operatingSystem: 'macOS 14 or later (Apple silicon)', applicationCategory: 'DeveloperApplication',
          downloadUrl: RELEASES, installUrl: abs(urlFor(lang, '/download')), license: 'https://opensource.org/licenses/MIT',
          isAccessibleForFree: true, inLanguage: ['en', 'tr'],
          offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
          author: { '@type': 'Organization', name: 'Enmera', url: 'https://github.com/enmerasoftware' },
          codeRepository: REPO,
        };
        if (version) app.softwareVersion = version;
        const ld = [app];
        if (faq.length) ld.push({ '@context': 'https://schema.org', '@type': 'FAQPage', mainEntity: faq });
        return head({ lang, path: '/', title, description, jsonld: ld });
      },
    });
  }

  function simple(name, lang, path, { css = [], js = [], nav = null, vars = {}, robots } = {}) {
    const { title, description } = meta(lang, name);
    return layout({ lang, path, nav, css, js, main: fill(page(name), vars), headParts: head({ lang, path, title, description, robots }) });
  }

  function notFound(lang) {
    const { title, description } = meta(lang, 'notfound');
    return layout({ lang, path: '/', langs: LANGS, main: page('404'), headParts: head({ lang, path: '/', title, description, robots: 'noindex', canonical: false }) });
  }

  // ---------- library ----------

  const KIND = { prompt: ['kind_prompt', 'Prompt', 'k-prompt'], race: ['kind_race', 'Race task', 'k-race'], skill: ['kind_skill', 'Skill pack', 'k-skill'] };
  const itemTitle = (lang, it) => (lang === 'tr' && it.title_tr ? it.title_tr : it.title);
  const itemSummary = (lang, it) => (lang === 'tr' && it.summary_tr ? it.summary_tr : it.summary);
  const hay = (it) => fold([it.title, it.summary, it.title_tr, it.summary_tr, it.tags.join(' '), it.programs.join(' '),
    it.programs.map((p) => PROGRAM_NAMES[p] ?? '').join(' ')].join(' '));
  const shelfBadge = (lang, it) => (!it.community ? ''
    : it.reviewed ? `<span class="kind k-commrev">${tt(lang, 'comm_badge_rev', 'Community · reviewed')}</span>`
      : `<span class="kind k-comm">${tt(lang, 'comm_badge_not', 'Community · not reviewed')}</span>`);

  /** Parses ?q=&kind=&tag=&program=&shelf=&sort= (source= is the old name of shelf). */
  function libraryState(params) {
    const get = (k) => (params.get(k) ?? '').slice(0, 200);
    const shelf = get('shelf') || get('source');
    return {
      q: get('q').trim(),
      kind: KIND[get('kind')] ? get('kind') : 'all',
      tag: /^[a-z0-9-]{1,40}$/.test(get('tag')) ? get('tag') : '',
      program: /^[a-z0-9-]{1,40}$/.test(get('program')) ? get('program') : '',
      shelf: shelf === 'reviewed' || shelf === 'community' ? shelf : 'all',
      sort: get('sort') === 'new' ? 'new' : 'top',
    };
  }

  function libraryHref(state, change) {
    const s = { ...state, ...change };
    const p = new URLSearchParams();
    if (s.q) p.set('q', s.q);
    if (s.kind !== 'all') p.set('kind', s.kind);
    if (s.program) p.set('program', s.program);
    if (s.tag) p.set('tag', s.tag);
    if (s.shelf !== 'all') p.set('shelf', s.shelf);
    if (s.sort !== 'top') p.set('sort', s.sort);
    const q = p.toString();
    return `/library${q ? `?${q}` : ''}`;
  }

  function matches(it, s) {
    if (s.kind !== 'all' && it.kind !== s.kind) return false;
    if (s.tag && !it.tags.includes(s.tag)) return false;
    if (s.program && !it.programs.includes(s.program)) return false;
    const h = hay(it);
    return fold(s.q).split(/\s+/).filter(Boolean).every((w) => h.includes(w));
  }

  function sortItems(list, sort) {
    return [...list].sort((a, b) => (sort === 'new'
      ? (b.created ?? '').localeCompare(a.created ?? '') || a.order - b.order
      : b.votes - a.votes || (a.community ? (b.created ?? '').localeCompare(a.created ?? '') : a.order - b.order)));
  }

  function card(lang, it, shown) {
    const k = KIND[it.kind];
    const attrs = [
      `data-id="${esc(it.id)}"`, `data-kind="${it.kind}"`, `data-shelf="${it.community ? 'community' : 'reviewed'}"`,
      `data-programs="${esc(it.programs.join(' '))}"`, `data-tags="${esc(it.tags.join(' '))}"`, `data-votes="${it.votes}"`,
      `data-created="${esc(it.created ?? '')}"`, `data-order="${it.order}"`, `data-hay="${esc(hay(it))}"`,
    ].join(' ');
    const likes = `<span class="likes" aria-label="${esc(t(lang, 'lp_likes_n', '{n} likes').replace('{n}', it.votes))}">${it.votes}</span>`;
    const progs = it.programs.map((p) => `<span class="prog">${esc(PROGRAM_NAMES[p] ?? p)}</span>`).join('');
    const when = it.community ? `${it.lang ? `<span class="lang-tag">${esc(it.lang)}</span>` : ''}<span class="when">${esc(it.author)} · ${esc(dateFmt(lang, it.created))}</span>` : '';
    const copy = it.text ? `<button type="button" class="btn btn-small item-copy" data-copy-id="${esc(it.id)}">${tt(lang, 'lp_copy_prompt', 'Copy prompt')}</button>` : '';
    return `<article class="item${it.community ? ` c-item${it.reviewed ? ' rev' : ''}` : ''}" ${attrs}${shown ? '' : ' hidden'}>`
      + `<div class="row"><span class="kind ${k[2]}">${tt(lang, k[0], k[1])}</span>${shelfBadge(lang, it)}`
      + `${it.test ? `<span class="test">✓ ${tt(lang, 'lp_has_test', 'test included')}</span>` : ''}${likes}</div>`
      + `<h3><a class="item-link" href="/library/${esc(it.id)}">${esc(itemTitle(lang, it))}</a></h3>`
      + `${itemSummary(lang, it) ? `<p>${esc(itemSummary(lang, it))}</p>` : ''}`
      + `<div class="progs">${progs}${when}</div>${copy}</article>`;
  }

  function libraryList(lang, { reviewed, community, query }) {
    const s = libraryState(query);
    const { title, description } = meta(lang, 'library');
    const all = [...reviewed, ...community];
    const pool = s.shelf === 'reviewed' ? reviewed : s.shelf === 'community' ? community : all;
    const counts = { all: pool.length, prompt: 0, race: 0, skill: 0 };
    pool.forEach((it) => counts[it.kind]++);
    const seg = (attr, value, current, label, extra = '') => `<a href="${esc(libraryHref(s, { [attr]: value }))}" data-${attr}="${esc(value)}"${value === current ? ' aria-current="true"' : ''}>${label}${extra}</a>`;
    const n = (k) => ` <b class="n" data-n="${k}">${counts[k]}</b>`;
    const tagCount = {};
    all.forEach((it) => it.tags.forEach((g) => { tagCount[g] = (tagCount[g] ?? 0) + 1; }));
    const tags = Object.keys(tagCount).sort((a, b) => tagCount[b] - tagCount[a] || a.localeCompare(b));
    const programs = [...new Set(all.flatMap((it) => it.programs))].sort((a, b) => Object.keys(PROGRAM_NAMES).indexOf(a) - Object.keys(PROGRAM_NAMES).indexOf(b));
    const hidden = (name, value) => (value ? `<input type="hidden" name="${name}" value="${esc(value)}">` : '');
    const tools = `<section class="wrap lib-tools" aria-label="${tt(lang, 'lp_filters', 'Filters')}">
    <form class="search" id="lib-search" role="search" action="/library" method="get">
      <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6.5" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M16 16l4.5 4.5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>
      <label class="sr-only" for="q">${tt(lang, 'lp_search_label', 'Search the Library')}</label>
      <input id="q" name="q" type="search" autocomplete="off" spellcheck="false" value="${esc(s.q)}" placeholder="${tt(lang, 'lp_search_ph', 'Search titles, summaries and tags…')}">
      <kbd aria-hidden="true">/</kbd>
      ${hidden('kind', s.kind !== 'all' && s.kind)}${hidden('tag', s.tag)}${hidden('shelf', s.shelf !== 'all' && s.shelf)}${hidden('sort', s.sort !== 'top' && s.sort)}
    </form>
    <div class="kinds seg-lg" role="group" aria-label="${tt(lang, 'lp_kind', 'Kind')}">
      ${seg('kind', 'all', s.kind, tt(lang, 'lp_all', 'All'), n('all'))}${seg('kind', 'prompt', s.kind, tt(lang, 'lp_prompts', 'Prompts'), n('prompt'))}${seg('kind', 'race', s.kind, tt(lang, 'lp_races', 'Race tasks'), n('race'))}${seg('kind', 'skill', s.kind, tt(lang, 'lp_skills', 'Skill packs'), n('skill'))}
    </div>
    <div class="tool-row">
      <div class="sources seg-lg" role="group" aria-label="${tt(lang, 'lp_source_label', 'Shelf')}">
        ${seg('shelf', 'all', s.shelf, tt(lang, 'lp_src_all', 'Everything'))}${seg('shelf', 'reviewed', s.shelf, tt(lang, 'lp_src_rev', 'Reviewed'))}${seg('shelf', 'community', s.shelf, tt(lang, 'lp_src_comm', 'Community'))}
      </div>
      <div class="pick">
        <label for="program">${tt(lang, 'lp_program', 'Program')}</label>
        <select id="program" name="program" form="lib-search">
          <option value="">${tt(lang, 'lp_any_program', 'Any program')}</option>
          ${programs.map((p) => `<option value="${esc(p)}"${p === s.program ? ' selected' : ''}>${esc(PROGRAM_NAMES[p] ?? p)}</option>`).join('')}
        </select>
        <noscript><button type="submit" form="lib-search" class="btn btn-small">${tt(lang, 'lp_apply', 'Apply')}</button></noscript>
      </div>
      <div class="sort seg-lg" role="group" aria-label="${tt(lang, 'lp_sort', 'Sort')}">
        ${seg('sort', 'top', s.sort, tt(lang, 'lp_top', 'Top'))}${seg('sort', 'new', s.sort, tt(lang, 'lp_new', 'New'))}
      </div>
    </div>
    <div class="tags" id="tags" role="group" aria-label="${tt(lang, 'lp_tags', 'Tags')}">
      ${tags.map((g) => `<a class="tag" href="${esc(libraryHref(s, { tag: g === s.tag ? '' : g }))}" data-tag="${esc(g)}"${g === s.tag ? ' aria-current="true"' : ''}>${esc(g)}</a>`).join('')}
    </div>
  </section>`;
    const revSorted = sortItems(reviewed, s.sort);
    const commSorted = sortItems(community, s.sort);
    const revShown = revSorted.filter((it) => matches(it, s)).length;
    const commShown = commSorted.filter((it) => matches(it, s)).length;
    const showing = (a, b) => esc(t(lang, 'lp_showing', '{n} of {total}').replace('{n}', a).replace('{total}', b));
    const texts = {};
    all.forEach((it) => { if (it.text) texts[it.id] = it.text; });
    let main = fill(page('library'), {
      tools,
      rev_line: showing(revShown, reviewed.length),
      rev_grid: revSorted.map((it) => card(lang, it, matches(it, s))).join(''),
      rev_state_hidden: revShown || !reviewed.length ? ' hidden' : '',
      comm_line: community.length ? showing(commShown, community.length) : '',
      comm_grid: commSorted.map((it) => card(lang, it, matches(it, s))).join(''),
      comm_state_hidden: commShown ? ' hidden' : '',
      comm_empty: community.length ? tt(lang, 'lp_none', 'Nothing matches. Try fewer words or another kind.')
        : tt(lang, 'lp_comm_empty', 'Nothing shared yet. Be the first: in Enterm, open the Library and press Share.'),
      texts: json(texts),
    });
    if (s.shelf === 'community') main = main.replace('id="reviewed"', 'id="reviewed" hidden');
    if (s.shelf === 'reviewed' || s.kind === 'skill') main = main.replace('id="community"', 'id="community" hidden');
    const ld = {
      '@context': 'https://schema.org', '@type': 'CollectionPage', name: title, description, url: abs(urlFor(lang, '/library')),
      mainEntity: { '@type': 'ItemList', numberOfItems: reviewed.length, itemListElement: reviewed.slice(0, 50).map((it, i) => ({ '@type': 'ListItem', position: i + 1, url: abs(urlFor(lang, `/library/${it.id}`)), name: itemTitle(lang, it) })) },
    };
    return layout({ lang, path: '/library', nav: 'library', css: ['library'], js: ['library'], main, headParts: head({ lang, path: '/library', title, description, jsonld: [ld] }) });
  }

  function libraryItem(lang, it) {
    const k = KIND[it.kind];
    const name = itemTitle(lang, it);
    const summary = itemSummary(lang, it);
    const indexable = !it.community || it.reviewed;
    const suffix = ` · ${t(lang, 'meta_item_suffix', 'Enterm Library')}`;
    const title = name.length + suffix.length <= 60 ? name + suffix : clip(name, 60);
    const pad = t(lang, `meta_item_pad_${it.kind}`, {
      prompt: 'A prompt for Claude Code, Codex, Gemini and other coding agents, from the Enterm Library.',
      race: 'A race task for Claude Code, Codex and Gemini with a test command, from the Enterm Library.',
      skill: 'A skill pack for coding agents that Enterm can review and add, from the Enterm Library.',
    }[it.kind]);
    const description = fitDescription(summary || name, pad, t(lang, 'meta_pad_site', 'Enterm is a free, open-source macOS app for AI coding agents.'));
    const path = `/library/${it.id}`;
    const date = it.created ? dateFmt(lang, it.created) : '';
    const row = (label, value) => (value ? `<dt>${label}</dt><dd>${value}</dd>` : '');
    const status = !it.community
      ? `<span class="kind k-rev">${tt(lang, 'lp_reviewed_badge', 'Reviewed')}</span>`
      : shelfBadge(lang, it);
    const ghPath = it.path ? `${REPO}/blob/main/library/${it.path}` : null;
    const pack = it.skill ? `https://github.com/${it.skill.repo}/tree/${it.skill.ref}/${it.skill.path}` : null;
    const main = `<main id="main" class="lib-page">
<section class="page lib-item">
  <div class="wrap">
    <nav class="crumbs" aria-label="${tt(lang, 'crumbs', 'Breadcrumb')}"><ol><li><a href="/">Enterm</a></li><li><a href="/library">${tt(lang, 'nav_library', 'Library')}</a></li><li aria-current="page">${esc(clip(name, 48))}</li></ol></nav>
    <div class="d-head"><span class="kind ${k[2]}">${tt(lang, k[0], k[1])}</span>${status}${it.test ? `<span class="test">✓ ${tt(lang, 'lp_has_test', 'test included')}</span>` : ''}<span class="likes" aria-label="${esc(t(lang, 'lp_likes_n', '{n} likes').replace('{n}', it.votes))}">${it.votes}</span></div>
    <h1>${esc(name)}</h1>
    ${summary ? `<p class="lead">${esc(summary)}</p>` : ''}
    ${it.community && !it.reviewed ? `<p class="d-warn small">${tt(lang, 'lp_d_warn', 'Community entry, shown without review. Read it fully before you run it.')}</p>` : ''}
    <div class="item-actions">
      <a class="btn btn-primary" href="enterm://library/${encodeURIComponent(it.id)}">${tt(lang, 'lp_open_app', 'Open in Enterm')}</a>
      <a class="btn" href="/download">${tt(lang, 'lp_download', 'Download Enterm')}</a>
      ${it.text ? `<button type="button" class="btn" data-copy-target="prompt-text">${tt(lang, 'lp_copy_prompt', 'Copy prompt')}</button>` : ''}
    </div>
    <p class="small muted">${tt(lang, 'lp_open_note', 'Open in Enterm shows this entry in the app’s Library, where you read it and then Run, Race It or Save it. Nothing runs by itself.')}</p>
    <dl class="d-meta">
      ${row(tt(lang, 'lp_programs', 'Programs'), it.programs.map((p) => `<span class="prog">${esc(PROGRAM_NAMES[p] ?? p)}</span>`).join(''))}
      ${row(tt(lang, 'lp_tags', 'Tags'), it.tags.map((g) => `<a class="tag" href="/library?tag=${esc(g)}">${esc(g)}</a>`).join(''))}
      ${row(tt(lang, 'lp_test', 'Test command'), it.test ? `<code>${esc(it.test)}</code>` : '')}
      ${row(tt(lang, 'lp_author', 'Author'), esc(it.author))}
      ${row(it.community ? tt(lang, 'lp_shared', 'Shared') : tt(lang, 'lp_added', 'Added'), date ? `<time datetime="${esc(it.created)}">${esc(date)}</time>` : '')}
      ${row(tt(lang, 'lp_lang', 'Language'), it.community && it.lang ? (it.lang === 'tr' ? 'Türkçe' : 'English') : '')}
      ${row(tt(lang, 'lp_license', 'Licence'), !it.community && it.kind !== 'skill' ? `<a href="${CC_BY}" rel="license">CC BY 4.0</a>` : '')}
    </dl>
    ${it.text ? `<div class="d-text-wrap"><div class="d-text-bar"><span>${tt(lang, 'lp_text', 'Prompt text')}</span><button type="button" class="btn btn-small btn-primary" data-copy-target="prompt-text">${tt(lang, 'lp_copy', 'Copy')}</button></div><pre class="d-text" id="prompt-text" tabindex="0">${esc(it.text)}</pre></div>` : ''}
    ${it.kind === 'skill' ? `<p class="muted">${tt(lang, 'lp_skill_note', 'A skill pack is a folder of files. In Enterm, Review Files and Add lists every file, the ones that can run something first, and adds it only when you press Add.')}</p>` : ''}
    <div class="d-links">
      ${ghPath ? `<a class="btn btn-small" href="${esc(ghPath)}">${tt(lang, 'lp_view_src', 'View on GitHub')}</a>` : ''}
      ${pack ? `<a class="btn btn-small" href="${esc(pack)}">${tt(lang, 'lp_view_pack', 'Browse the pack’s files')}</a>` : ''}
      <a class="btn btn-small" href="/library">${tt(lang, 'lp_back', 'All Library entries')}</a>
    </div>
  </div>
</section>
</main>`;
    const work = {
      '@context': 'https://schema.org', '@type': 'CreativeWork', name, description: summary || name, url: abs(urlFor(lang, path)),
      author: it.community ? { '@type': 'Person', name: it.author } : { '@type': 'Organization', name: it.author },
      keywords: it.tags.join(', '), genre: { prompt: 'Prompt', race: 'Race task', skill: 'Skill pack' }[it.kind],
      inLanguage: it.community ? it.lang || 'en' : 'en',
      isPartOf: { '@type': 'CollectionPage', name: 'Enterm Library', url: abs(urlFor(lang, '/library')) },
    };
    if (it.created) work.dateCreated = it.created;
    if (it.modified) work.dateModified = it.modified;
    if (!it.community && it.kind !== 'skill') work.license = CC_BY;
    if (it.text) work.text = it.text;
    return layout({
      lang, path, nav: 'library', css: ['library', 'pages'], main,
      headParts: head({
        lang, path, title, description, type: 'article', robots: indexable ? null : 'noindex',
        jsonld: [work, breadcrumbs(lang, [['Enterm', '/'], [t(lang, 'nav_library', 'Library'), '/library'], [name, path]])],
      }),
    });
  }

  // ---------- race shares ----------

  function race(lang, r) {
    const path = `/race/${r.id}`;
    const lanes = [...r.entrants].sort((a, b) => (a.place ?? 99) - (b.place ?? 99));
    const winner = lanes.find((e) => e.winner) ?? lanes.find((e) => e.place === 1);
    const names = lanes.map((e) => PROGRAM_NAMES[e.program]);
    const task = r.task.replace(/\s+/g, ' ').trim();
    const title = clip(`${t(lang, 'race_meta_prefix', 'Race')}: ${task}`, 60);
    const list = names.length === 2 ? names.join(t(lang, 'and', ' and ')) : `${names.slice(0, -1).join(', ')}${t(lang, 'and', ' and ')}${names[names.length - 1]}`;
    const lead = winner
      ? t(lang, 'race_meta_won', '{w} won a race against {others} on this task.').replace('{w}', PROGRAM_NAMES[winner.program]).replace('{others}', lanes.filter((e) => e !== winner).map((e) => PROGRAM_NAMES[e.program]).join(t(lang, 'and', ' and ')))
      : t(lang, 'race_meta_ran', '{list} raced on this task.').replace('{list}', list);
    const description = fitDescription(`${lead} “${clip(task, 70)}”`, t(lang, 'race_meta_pad', 'Times, changed lines and test results, shared from Enterm.'));
    const testCell = (v) => (v === 'passed' ? `<span class="t-pass">${tt(lang, 'race_passed', 'Passed')}</span>` : v === 'failed' ? `<span class="t-fail">${tt(lang, 'race_failed', 'Failed')}</span>` : '–');
    const rows = lanes.map((e) => `<tr${e.winner ? ' class="win"' : ''}>
        <td class="place">${e.place ? `<span class="medal m${Math.min(e.place, 4)}">${e.place}</span>` : `<span class="dnf">${tt(lang, 'race_dnf', 'Did not finish')}</span>`}</td>
        <th scope="row"><span class="who"><span class="spark s-${e.program}" aria-hidden="true"></span>${esc(PROGRAM_NAMES[e.program])}</span>${e.winner ? ` <span class="kind k-win">${tt(lang, 'race_winner', 'Winner')}</span>` : ''}</th>
        <td class="num">${e.place ? clock(e.seconds) : '–'}</td>
        <td class="num">${e.files}</td>
        <td class="num"><span class="add">+${e.insertions}</span> <span class="del">−${e.deletions}</span></td>
        <td>${testCell(e.tests)}</td>
      </tr>`).join('');
    const img = r.card ? { url: abs(`/race/${r.id}.png`), width: r.card.width, height: r.card.height, alt: t(lang, 'race_card_alt', 'Race result card: {list}').replace('{list}', list) } : null;
    const main = `<main id="main">
<section class="page race-page">
  <div class="wrap">
    <span class="eyebrow">${tt(lang, 'race_share_eyebrow', 'Race results')}</span>
    <h1 class="race-task">${esc(r.task)}</h1>
    <p class="muted small race-sub">${esc(t(lang, 'race_shared_on', 'Shared from Enterm on {date}').replace('{date}', dateFmt(lang, r.created)))}${r.test ? ` · ${tt(lang, 'lp_test', 'Test command')}: <code>${esc(r.test)}</code>` : ''}</p>
    <div class="race-grid${img ? '' : ' no-card'}">
      <div class="panel race-table-wrap" tabindex="0" role="region" aria-label="${tt(lang, 'race_results', 'Race Results')}">
        <table class="race-table">
          <thead><tr><th scope="col">${tt(lang, 'race_col_place', 'Place')}</th><th scope="col">${tt(lang, 'race_col_agent', 'Agent')}</th><th scope="col" class="num">${tt(lang, 'race_col_time', 'Time')}</th><th scope="col" class="num">${tt(lang, 'race_col_files', 'Files')}</th><th scope="col" class="num">${tt(lang, 'race_col_lines', 'Lines')}</th><th scope="col">${tt(lang, 'race_col_tests', 'Tests')}</th></tr></thead>
          <tbody>${rows}</tbody>
        </table>
      </div>
      ${img ? `<figure class="race-card"><a href="/race/${esc(r.id)}.png"><img src="/race/${esc(r.id)}.png" width="${img.width}" height="${img.height}" alt="${esc(img.alt)}" decoding="async"></a></figure>` : ''}
    </div>
    <p class="small muted">${tt(lang, 'race_note', 'Line counts don\'t show quality; look at the diff and the tests.')}</p>
    <div class="panel race-cta">
      <h2>${tt(lang, 'race_cta_h', 'Race your own agents')}</h2>
      <p class="muted">${tt(lang, 'race_cta_p', 'Enterm gives the same task to Claude Code, Codex and Gemini, each in its own git worktree, times them, runs your tests and merges the winner. Free and open source for macOS.')}</p>
      <div class="hero-cta"><a class="btn btn-primary" href="/download">${tt(lang, 'lp_download', 'Download Enterm')}</a><a class="btn" href="/docs/race">${tt(lang, 'race_more', 'How races work')}</a></div>
    </div>
  </div>
</section>
</main>`;
    return layout({ lang, path, css: ['pages'], main, headParts: head({ lang, path, title, description, type: 'article', image: img, robots: 'noindex' }) });
  }

  // ---------- docs and changelog (English only) ----------

  function docsNav(current) {
    return `<nav class="docs-nav" aria-label="Docs"><ul>
      <li><a href="/docs"${current === '' ? ' aria-current="page"' : ''}>Overview</a></li>
      ${DOCS.map((slug) => {
        const d = content.doc(slug);
        return d ? `<li><a href="/docs/${slug}"${slug === current ? ' aria-current="page"' : ''}>${esc(d.title)}</a></li>` : '';
      }).join('')}
      <li><a href="/changelog"${current === 'changelog' ? ' aria-current="page"' : ''}>Changelog</a></li>
    </ul></nav>`;
  }

  function docsIndex() {
    const [title, description] = META.docs;
    const list = content.docSummaries().map((d) => `<li><a href="/docs/${d.slug}"><b>${esc(d.title)}</b><span>${d.summary}</span></a></li>`).join('');
    const main = `<main id="main">
<section class="page docs-page">
  <div class="wrap docs-wrap">
    ${docsNav('')}
    <div class="docs-body prose">
      <span class="eyebrow">Docs</span>
      <h1>Enterm documentation</h1>
      <p class="lead">How Enterm works, for people using it and for people reading the code. For installing, see <a href="/download">Download</a>; for what changed, the <a href="/changelog">changelog</a>.</p>
      <ul class="docs-list">${list}</ul>
      <p class="small muted">These pages are copies of <a href="${REPO}/tree/main/docs">docs/ on GitHub</a>.</p>
    </div>
  </div>
</section>
</main>`;
    return layout({ lang: 'en', path: '/docs', langs: ['en'], nav: 'docs', css: ['pages'], main, headParts: head({ lang: 'en', path: '/docs', langs: ['en'], title, description, jsonld: [breadcrumbs('en', [['Enterm', '/'], ['Docs', '/docs']])] }) });
  }

  function doc(slug) {
    const d = content.doc(slug);
    if (!d) return null;
    const path = `/docs/${slug}`;
    const title = clip(`${d.title} · Enterm docs`, 60);
    const description = fitDescription(d.description || d.title, 'Part of the documentation of Enterm, the free macOS canvas for AI coding agents.');
    const body = d.html.replace(/<h1 id="[^"]*">[\s\S]*?<\/h1>\n?/, '');
    const main = `<main id="main">
<section class="page docs-page">
  <div class="wrap docs-wrap">
    ${docsNav(slug)}
    <article class="docs-body prose md">
      <nav class="crumbs" aria-label="Breadcrumb"><ol><li><a href="/">Enterm</a></li><li><a href="/docs">Docs</a></li><li aria-current="page">${esc(d.title)}</li></ol></nav>
      <h1>${esc(d.title)}</h1>
      ${body}
      <p class="small muted doc-foot">${d.modified ? `Last changed ${esc(dateFmt('en', d.modified))}. ` : ''}<a href="${REPO}/blob/main/docs/${slug}.md">View or edit on GitHub</a></p>
    </article>
  </div>
</section>
</main>`;
    const article = { '@context': 'https://schema.org', '@type': 'TechArticle', headline: d.title, description, url: abs(path), inLanguage: 'en', author: { '@type': 'Organization', name: 'Enmera' } };
    if (d.modified) article.dateModified = d.modified;
    return layout({ lang: 'en', path, langs: ['en'], nav: 'docs', css: ['pages'], main, headParts: head({ lang: 'en', path, langs: ['en'], title, description, type: 'article', jsonld: [article, breadcrumbs('en', [['Enterm', '/'], ['Docs', '/docs'], [d.title, path]])] }) });
  }

  function changelog() {
    const c = content.changelog();
    if (!c) return null;
    const [title, description] = META.changelog;
    const main = `<main id="main">
<section class="page docs-page">
  <div class="wrap docs-wrap">
    ${docsNav('changelog')}
    <article class="docs-body prose md changelog">
      <span class="eyebrow">Changelog</span>
      <h1>What is new in Enterm</h1>
      <p class="lead">Every notable change, newest first. <a href="/download">Download the latest version</a>, or get every build on the <a href="${REPO}/releases">releases page</a>.</p>
      ${c.html}
    </article>
  </div>
</section>
</main>`;
    return layout({ lang: 'en', path: '/changelog', langs: ['en'], css: ['pages'], main, headParts: head({ lang: 'en', path: '/changelog', langs: ['en'], title, description, jsonld: [breadcrumbs('en', [['Enterm', '/'], ['Changelog', '/changelog']])] }) });
  }

  // ---------- sitemap and robots ----------

  function sitemap(entries) {
    const url = (e) => {
      const alts = e.langs.length > 1
        ? [...e.langs.map((l) => `<xhtml:link rel="alternate" hreflang="${l}" href="${esc(abs(urlFor(l, e.path)))}"/>`), `<xhtml:link rel="alternate" hreflang="x-default" href="${esc(abs(urlFor('en', e.path)))}"/>`].join('')
        : '';
      return e.langs.map((l) => `<url><loc>${esc(abs(urlFor(l, e.path)))}</loc>${e.lastmod ? `<lastmod>${esc(e.lastmod)}</lastmod>` : ''}${alts}</url>`).join('\n');
    };
    return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n${entries.map(url).join('\n')}\n</urlset>\n`;
  }

  function robots() {
    return `User-agent: *\nAllow: /\nDisallow: /admin\nDisallow: /api/\n\nSitemap: ${abs('/sitemap.xml')}\n`;
  }

  return { home, simple, notFound, libraryList, libraryItem, race, docsIndex, doc, changelog, sitemap, robots, trScript, meta, t };
}

function plainText(html) {
  return html.replace(/<[^>]+>/g, '').replace(/&#39;/g, "'").replace(/&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim();
}
