// Enterm's website, the Library's community shelf and shared race results, at https://enterm.enmeraapps.com.
//
// Renders the site's pages (English at /…, Turkish at /tr/…) from pages/, the Library index, the docs and the
// changelog, serves public/ and a small JSON API: people share prompts, race tasks and race results from the Enterm
// app, they are published at once after automatic checks, and anyone can like or report Library items. Likes and
// reports are counted per install with a random id the app makes; the server keeps only salted one-way hashes of it
// and of the IP address. A maintainer reviews, hides or removes items and races on /admin with a token kept here.
// The apps' usage reports, sent only by people who allowed it, are added to that day's totals and not kept.
//
// Zero dependencies, Node 20+. Settings by environment:
//   PORT, HOST          where it listens (127.0.0.1:8788); nginx sends WebSocket upgrades to the relay, the rest here
//   DATA_DIR            where data.json, usage.json, race cards, the salt and the admin token live ($STATE_DIRECTORY under systemd)
//   PUBLIC_DIR          static files (./public)
//   CONTENT_DIR         library/index.json, docs/, CHANGELOG.md (./content when deployed, else the repository)
//   PUBLIC_URL          the site's address in links and share URLs (https://enterm.enmeraapps.com)
//   INDEX_URL           where the reviewed index is refreshed from ("" turns it off)
//   TAGS_FILE           the allowed tags (./TAGS.md, copied from library/TAGS.md)

import { createServer } from 'node:http';
import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import { readFileSync, writeFileSync, renameSync, mkdirSync, existsSync, statSync, createReadStream, chmodSync, rmSync } from 'node:fs';
import { join, resolve, extname, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync, brotliCompressSync, constants as zlib } from 'node:zlib';
import { PROGRAMS, RACE_PROGRAMS, unsafe, parseTags } from './rules.mjs';
import { Content, INDEX_URL } from './content.mjs';
import { createRenderer } from './render.mjs';

const here = dirname(fileURLToPath(import.meta.url));

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8', '.json': 'application/json; charset=utf-8', '.svg': 'image/svg+xml',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.webp': 'image/webp',
  '.ico': 'image/x-icon', '.txt': 'text/plain; charset=utf-8', '.xml': 'application/xml; charset=utf-8',
  '.woff2': 'font/woff2', '.mp4': 'video/mp4', '.webm': 'video/webm', '.webmanifest': 'application/manifest+json',
};
const COMPRESSIBLE = /^(text\/|application\/(json|xml|manifest\+json)|image\/svg)/;

const SECURITY = {
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'strict-origin-when-cross-origin',
  'x-frame-options': 'DENY',
  'permissions-policy': 'camera=(), microphone=(), geolocation=()',
};

export const LIMITS = {
  submitPerHour: 5, submitPerDay: 20, votesPerHour: 300, reportsPerHour: 30,
  reportsToHide: 3, maxItems: 5000, bodyBytes: 64 * 1024,
  maxRaces: 20000, raceBodyBytes: 1024 * 1024, cardBytes: 600 * 1024,
  usagePerHour: 60, usageBodyBytes: 2048, usageVersions: 60,
};

/** The parts of Enterm that are counted, the same list as UsageFeature in Sources/EntermCore/Usage.swift. */
export const USAGE_FEATURES = [
  'session', 'terminal', 'chat', 'canvas', 'race', 'timeline', 'library', 'approvals',
  'board', 'team', 'changes', 'files', 'browser', 'design', 'voice', 'phone', 'ssh',
  'cost', 'history', 'schedule', 'whiteboard', 'simulator',
];

/** Checks a usage report. Returns { report } or { error }. A name this server does not know yet is left out. */
export function validateUsage(body) {
  if (!body || typeof body !== 'object') return { error: 'The request is not a JSON object.' };
  if (body.app !== 'mac' && body.app !== 'iphone') return { error: 'App must be mac or iphone.' };
  if (typeof body.version !== 'string' || !/^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(body.version)) return { error: 'Version must look like 1.2.3.' };
  if (!Array.isArray(body.used) || body.used.length > 100) return { error: 'Used must be a list of names.' };
  if (['week', 'month', 'first'].some((k) => typeof body[k] !== 'boolean')) return { error: 'Week, month and first must be true or false.' };
  const { app, version, week, month, first } = body;
  return { report: { app, version, week, month, first, used: USAGE_FEATURES.filter((f) => body.used.includes(f)) } };
}

/** Sums per day and app: how many reports, how many were the first of their week, month or ever, versions and parts.
 *  A report is added here and forgotten; there is no row per report, install or address. */
class Usage {
  constructor(dir, maxVersions) {
    this.file = join(dir, 'usage.json');
    this.maxVersions = maxVersions;
    this.days = existsSync(this.file) ? JSON.parse(readFileSync(this.file, 'utf8')).days ?? {} : {};
  }

  add(report, now = new Date()) {
    const day = (this.days[now.toISOString().slice(0, 10)] ??= {});
    const sum = (day[report.app] ??= { open: 0, week: 0, month: 0, first: 0, versions: {}, used: {} });
    sum.open++;
    for (const key of ['week', 'month', 'first']) if (report[key]) sum[key]++;
    const known = report.version in sum.versions || Object.keys(sum.versions).length < this.maxVersions;
    const version = known ? report.version : 'other';
    sum.versions[version] = (sum.versions[version] ?? 0) + 1;
    for (const f of report.used) sum.used[f] = (sum.used[f] ?? 0) + 1;
    const temp = `${this.file}.${process.pid}.tmp`;
    writeFileSync(temp, JSON.stringify({ days: this.days }));
    renameSync(temp, this.file);
  }
}

/** Checks a share. Returns { item } with the cleaned fields, or { error, field }. */
export function validate(body, tags) {
  const fail = (field, error) => ({ field, error });
  if (!body || typeof body !== 'object') return fail(null, 'The request is not a JSON object.');
  const line = (v) => typeof v === 'string' && !/[\r\n]/.test(v);
  const kind = body.kind;
  if (kind !== 'prompt' && kind !== 'race') return fail('kind', 'Kind must be prompt or race.');
  const title = typeof body.title === 'string' ? body.title.trim() : '';
  if (!line(body.title) || [...title].length < 3 || [...title].length > 60) return fail('title', 'The title must be one line of 3 to 60 characters.');
  const summary = typeof body.summary === 'string' ? body.summary.trim() : '';
  if (!line(body.summary) || [...summary].length < 10 || [...summary].length > 200) return fail('summary', 'The summary must be one line of 10 to 200 characters.');
  const text = typeof body.text === 'string' ? body.text.replace(/\r\n/g, '\n').trim() : '';
  if ([...text].length < 80) return fail('text', 'The prompt must be at least 80 characters.');
  if ([...text].length > 8000) return fail('text', 'The prompt must be at most 8000 characters.');
  const programs = Array.isArray(body.programs) ? [...new Set(body.programs)] : [];
  if (programs.length === 0 || programs.some((p) => !PROGRAMS.includes(p))) return fail('programs', `Choose programs from: ${PROGRAMS.join(', ')}.`);
  const tagList = Array.isArray(body.tags) ? [...new Set(body.tags)] : [];
  if (tagList.length > 4 || tagList.some((t) => !tags.includes(t))) return fail('tags', 'Use at most 4 tags from the list.');
  let test = null;
  if (kind === 'race') {
    test = typeof body.test === 'string' ? body.test.trim() : '';
    if (!line(body.test) || test.length === 0 || test.length > 200) return fail('test', 'A race task needs a one-line test command of at most 200 characters.');
    if (programs.filter((p) => RACE_PROGRAMS.includes(p)).length < 2) return fail('programs', `A race task needs at least two of: ${RACE_PROGRAMS.join(', ')}.`);
  }
  const author = typeof body.author === 'string' ? body.author.trim() : '';
  if (author.length > 40 || (author && !/^[\p{L}\p{N} ._-]+$/u.test(author))) return fail('author', 'The name may have letters, digits, spaces, dots, dashes and underscores, 40 at most.');
  const lang = body.lang === 'tr' ? 'tr' : 'en';
  for (const [field, value] of [['title', title], ['summary', summary], ['text', text], ['test', test ?? '']]) {
    const why = unsafe(value);
    if (why) return fail(field, `This ${field === 'text' ? 'prompt' : field} ${why}. Remove it and try again.`);
  }
  return { item: { kind, title, summary, text, test, programs, tags: tagList, author: author || 'anonymous', lang } };
}

const PNG = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

/** Checks a shared race. Returns { race, png } with the cleaned fields and the card's bytes, or { error, field }. */
export function validateRace(body, limits = LIMITS) {
  const fail = (field, error) => ({ field, error });
  if (!body || typeof body !== 'object') return fail(null, 'The request is not a JSON object.');
  const task = typeof body.task === 'string' ? body.task.replace(/\r\n?/g, '\n').trim() : '';
  if ([...task].length < 3 || [...task].length > 300) return fail('task', 'The task must be 3 to 300 characters.');
  let test = null;
  if (body.test != null) {
    if (typeof body.test !== 'string' || /[\r\n]/.test(body.test)) return fail('test', 'The test command must be one line.');
    test = body.test.trim() || null;
    if (test && test.length > 200) return fail('test', 'The test command must be at most 200 characters.');
  }
  const list = body.entrants;
  if (!Array.isArray(list) || list.length < 2 || list.length > 3) return fail('entrants', 'A race has two or three entrants.');
  const count = (v) => Number.isInteger(v) && v >= 0 && v <= 10_000_000;
  const seen = new Set();
  const entrants = [];
  for (const e of list) {
    if (!e || typeof e !== 'object' || !RACE_PROGRAMS.includes(e.program) || seen.has(e.program)) {
      return fail('entrants', `Each entrant is one of ${RACE_PROGRAMS.join(', ')}, once.`);
    }
    seen.add(e.program);
    const place = e.place ?? null;
    if (place !== null && !(Number.isInteger(place) && place >= 1 && place <= list.length)) return fail('entrants', 'A place is a whole number from 1, or null for did not finish.');
    const seconds = e.seconds ?? null;
    if (seconds !== null && !(typeof seconds === 'number' && isFinite(seconds) && seconds >= 0 && seconds <= 30 * 86400)) return fail('entrants', 'Seconds must be a number of at least 0, or null.');
    if (!count(e.files) || !count(e.insertions) || !count(e.deletions)) return fail('entrants', 'Files, insertions and deletions are whole numbers of at least 0.');
    const tests = e.tests ?? null;
    if (tests !== null && tests !== 'passed' && tests !== 'failed') return fail('entrants', 'Tests must be passed, failed or null.');
    if (e.winner !== undefined && typeof e.winner !== 'boolean') return fail('entrants', 'Winner must be true or false.');
    entrants.push({ program: e.program, place, seconds: seconds === null ? null : Math.round(seconds * 10) / 10, files: e.files, insertions: e.insertions, deletions: e.deletions, tests, winner: !!e.winner });
  }
  if (entrants.filter((e) => e.winner).length > 1) return fail('entrants', 'At most one winner.');
  for (const [field, value] of [['task', task], ['test', test ?? '']]) {
    const why = unsafe(value);
    if (why) return fail(field, `This ${field} ${why}. Remove it and try again.`);
  }
  const raw = typeof body.card === 'string' ? body.card.replace(/\s+/g, '') : '';
  if (!raw || !/^[A-Za-z0-9+/]+={0,2}$/.test(raw) || raw.length > Math.ceil(limits.cardBytes / 3) * 4 + 4) return fail('card', `The card must be a base64 PNG of at most ${Math.round(limits.cardBytes / 1024)} KB.`);
  const png = Buffer.from(raw, 'base64');
  if (png.length > limits.cardBytes) return fail('card', `The card must be a base64 PNG of at most ${Math.round(limits.cardBytes / 1024)} KB.`);
  if (png.length < 33 || !png.subarray(0, 8).equals(PNG) || png.toString('latin1', 12, 16) !== 'IHDR') return fail('card', 'The card is not a PNG image.');
  const width = png.readUInt32BE(16), height = png.readUInt32BE(20);
  if (!width || !height || width > 8000 || height > 8000) return fail('card', 'The card has an unusable size.');
  return { race: { task, test, entrants, lang: body.lang === 'tr' ? 'tr' : 'en', card: { width, height, bytes: png.length } }, png };
}

/** The store: one JSON file, written whole and renamed into place after every change. Race cards are files beside it. */
class Store {
  constructor(dir) {
    this.dir = dir;
    mkdirSync(dir, { recursive: true });
    this.file = join(dir, 'data.json');
    this.cards = join(dir, 'races');
    mkdirSync(this.cards, { recursive: true });
    const saved = existsSync(this.file) ? JSON.parse(readFileSync(this.file, 'utf8')) : {};
    this.items = saved.items ?? [];
    this.votes = saved.votes ?? {}; // id → [device hashes]
    this.races = saved.races ?? [];
    this.salt = this.secret('salt');
    this.adminToken = this.secret('admin-token');
  }

  secret(name) {
    const file = join(this.dir, name);
    if (!existsSync(file)) {
      writeFileSync(file, randomBytes(32).toString('hex') + '\n', { mode: 0o600 });
      chmodSync(file, 0o600);
    }
    return readFileSync(file, 'utf8').trim();
  }

  hash(value) { return createHash('sha256').update(this.salt).update('\0').update(String(value)).digest('hex').slice(0, 32); }

  save() {
    const temp = `${this.file}.${process.pid}.tmp`;
    writeFileSync(temp, JSON.stringify({ items: this.items, votes: this.votes, races: this.races }));
    renameSync(temp, this.file);
  }

  count(id) { return this.votes[id]?.length ?? 0; }

  cardFile(id) { return join(this.cards, `${id}.png`); }

  removeRace(race) {
    this.races = this.races.filter((r) => r !== race);
    rmSync(this.cardFile(race.id), { force: true });
  }
}

/** What anyone may see of an item; the hashes and reports stay on the server. */
function publicItem(item, store) {
  const { id, kind, title, summary, text, test, programs, tags, author, lang, created, reviewed } = item;
  return { id, kind, title, summary, text, test: test ?? undefined, programs, tags, author, lang, created, reviewed: !!reviewed, votes: store.count(id) };
}

function adminItem(item, store) {
  return { ...publicItem(item, store), hidden: !!item.hidden, hiddenReason: item.hiddenReason ?? null, reports: (item.reports ?? []).map((r) => ({ reason: r.reason, at: r.at })) };
}

function publicRace(race) {
  const { id, task, test, lang, entrants, card, created } = race;
  return { id, task, test, lang, entrants, card, created };
}

/** Sliding-window counters kept in memory: a restart forgives everyone, which is fine at this size. */
class Limiter {
  constructor() { this.hits = new Map(); }
  allow(key, max, windowMs, now = Date.now()) {
    const list = (this.hits.get(key) ?? []).filter((t) => now - t < windowMs);
    if (list.length >= max) { this.hits.set(key, list); return false; }
    list.push(now);
    this.hits.set(key, list);
    if (this.hits.size > 50000) this.hits.clear();
    return true;
  }
}

const HOUR = 3600_000;
const DAY = 24 * HOUR;
const RACE_ID = /^[A-Za-z0-9_-]{8}$/;
const DOC_SLUG = /^[a-z][a-z-]{0,40}$/;

const etagOf = (buf) => `"${createHash('sha1').update(buf).digest('base64url').slice(0, 22)}"`;
const fresh = (req, etag) => String(req.headers['if-none-match'] ?? '').split(',').some((t) => t.trim().replace(/^W\//, '') === etag.replace(/^W\//, ''));

/** The response body in the best encoding the client accepts; compressed copies are kept on the entry. */
function encoded(req, entry) {
  if (!COMPRESSIBLE.test(entry.type) || entry.body.length < 1024) return [entry.body, null];
  const accept = String(req.headers['accept-encoding'] ?? '');
  if (/\bbr\b/.test(accept)) {
    entry.br ??= brotliCompressSync(entry.body, { params: { [zlib.BROTLI_PARAM_QUALITY]: 5, [zlib.BROTLI_PARAM_SIZE_HINT]: entry.body.length } });
    return [entry.br, 'br'];
  }
  if (/\bgzip\b/.test(accept)) {
    entry.gz ??= gzipSync(entry.body, { level: 6 });
    return [entry.gz, 'gzip'];
  }
  return [entry.body, null];
}

export function startServer({
  port = 0, host = '127.0.0.1', dataDir, publicDir = join(here, 'public'), pagesDir = join(here, 'pages'),
  i18nFile = join(here, 'i18n', 'tr.json'), contentDir, indexURL = INDEX_URL, base = 'https://enterm.enmeraapps.com',
  tagsFile = join(here, 'TAGS.md'), adminFile = join(here, 'admin.html'), limits = LIMITS,
} = {}) {
  const store = new Store(dataDir ?? process.env.STATE_DIRECTORY ?? join(here, '.data'));
  const tags = existsSync(tagsFile) ? parseTags(readFileSync(tagsFile, 'utf8')) : [];
  const usage = new Usage(store.dir, limits.usageVersions);
  const limiter = new Limiter();
  const root = resolve(publicDir);
  const origin = base.replace(/\/+$/, '');

  // Rendered pages are kept until something they show changes: a share, a like, an admin action, a new index.
  let generation = 0;
  const pages = new Map();
  const changed = () => { generation++; pages.clear(); };
  const content = new Content({
    dir: contentDir ?? (existsSync(join(here, 'content')) ? join(here, 'content') : join(here, '..')),
    indexURL: indexURL || null, onChange: changed,
  });
  const render = createRenderer({ base: origin, pagesDir, publicDir: root, trFile: i18nFile, content });

  const send = (res, status, body, headers = {}) => {
    const json = typeof body !== 'string';
    res.writeHead(status, { ...SECURITY, 'content-type': json ? 'application/json; charset=utf-8' : 'text/plain; charset=utf-8', 'cache-control': 'no-store', ...headers });
    res.end(json ? JSON.stringify(body) : body);
  };

  /** Sends a kept or freshly made entry { status, type, body, etag, headers } with ETag and compression. */
  const deliver = (req, res, entry, extra = {}) => {
    entry.etag ??= etagOf(entry.body);
    const headers = { ...SECURITY, 'content-type': entry.type, etag: entry.etag, vary: 'Accept-Encoding', 'cache-control': 'public, max-age=0, must-revalidate', ...entry.headers, ...extra };
    if (entry.status === 200 && fresh(req, entry.etag)) { res.writeHead(304, headers); return res.end(); }
    const [body, encoding] = encoded(req, entry);
    if (encoding) headers['content-encoding'] = encoding;
    headers['content-length'] = body.length;
    res.writeHead(entry.status, headers);
    res.end(req.method === 'HEAD' ? undefined : body);
  };

  const htmlEntry = (html, status = 200, headers = {}) => ({ status, type: TYPES['.html'], body: Buffer.from(html), headers });

  /** A page from the cache, or made by `make` (which returns an entry or null for not found) and kept. */
  const cached = (key, make) => {
    const hit = pages.get(key);
    if (hit) return hit;
    const entry = make();
    if (entry && key) {
      if (pages.size > 1000) pages.clear();
      pages.set(key, entry);
    }
    return entry;
  };

  const clientIP = (req) => {
    const local = ['127.0.0.1', '::1', '::ffff:127.0.0.1'].includes(req.socket.remoteAddress);
    const forwarded = local ? (req.headers['cf-connecting-ip'] || String(req.headers['x-forwarded-for'] ?? '').split(',')[0].trim()) : '';
    return forwarded || req.socket.remoteAddress || 'unknown';
  };

  const readJSON = (req, max = limits.bodyBytes) => new Promise((done) => {
    let size = 0;
    const chunks = [];
    req.on('data', (chunk) => {
      size += chunk.length;
      if (size > max) { done({ tooLarge: true }); req.destroy(); return; }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try { done({ body: JSON.parse(Buffer.concat(chunks).toString('utf8') || 'null') }); } catch { done({ body: null }); }
    });
    req.on('error', () => done({ body: null }));
  });

  const deviceOf = (body) => (typeof body?.device === 'string' && body.device.length >= 16 && body.device.length <= 128 ? body.device : null);
  const isAdmin = (req) => {
    const given = Buffer.from(String(req.headers.authorization ?? '').replace(/^Bearer\s+/i, ''));
    const wanted = Buffer.from(store.adminToken);
    return given.length === wanted.length && timingSafeEqual(given, wanted);
  };
  const sharesAllowed = (prefix, ip, who) => limiter.allow(`${prefix}:h:${ip}`, limits.submitPerHour, HOUR) && limiter.allow(`${prefix}:h:${who}`, limits.submitPerHour, HOUR)
    && limiter.allow(`${prefix}:d:${ip}`, limits.submitPerDay, DAY) && limiter.allow(`${prefix}:d:${who}`, limits.submitPerDay, DAY);
  const raceURL = (race) => `${origin}${race.lang === 'tr' ? '/tr' : ''}/race/${race.id}`;

  async function api(req, res, path) {
    const ip = store.hash(`ip:${clientIP(req)}`);

    if (req.method === 'GET' && path === '/api/library/community') {
      const sort = new URL(req.url, 'http://x').searchParams.get('sort');
      const visible = store.items.filter((i) => !i.hidden).map((i) => publicItem(i, store));
      visible.sort(sort === 'new' ? (a, b) => b.created.localeCompare(a.created) : (a, b) => b.votes - a.votes || b.created.localeCompare(a.created));
      return send(res, 200, { items: visible }, { 'cache-control': 'public, max-age=15' });
    }
    if (req.method === 'GET' && path === '/api/library/votes') {
      const votes = Object.fromEntries(Object.keys(store.votes).map((id) => [id, store.count(id)]).filter(([, n]) => n > 0));
      return send(res, 200, { votes }, { 'cache-control': 'public, max-age=15' });
    }

    // The address only counts towards the limit, in memory; nothing about it goes into the totals.
    if (req.method === 'POST' && path === '/api/usage') {
      const { body, tooLarge } = await readJSON(req, limits.usageBodyBytes);
      if (tooLarge) return send(res, 413, { error: 'Too large.' });
      const { report, error } = validateUsage(body);
      if (error) return send(res, 400, { error });
      if (!limiter.allow(`usage:${ip}`, limits.usagePerHour, HOUR)) return send(res, 429, { error: 'Too many reports from this address.' });
      usage.add(report);
      return send(res, 200, { ok: true });
    }

    if (req.method === 'POST' && (path === '/api/race/share' || path === '/api/race/delete')) {
      const { body, tooLarge } = await readJSON(req, path === '/api/race/share' ? limits.raceBodyBytes : limits.bodyBytes);
      if (tooLarge) return send(res, 413, { error: 'Too large.' });
      const device = deviceOf(body);
      if (!device) return send(res, 400, { error: 'Missing install id.' });
      const who = store.hash(`device:${device}`);
      if (path === '/api/race/delete') {
        const race = store.races.find((r) => r.id === body.id);
        if (!race) return send(res, 404, { error: 'Unknown race.' });
        if (race.by !== who) return send(res, 403, { error: 'Only the Mac that shared it can delete it.' });
        store.removeRace(race);
        store.save();
        changed();
        return send(res, 200, { ok: true });
      }
      if (!sharesAllowed('race', ip, who)) return send(res, 429, { error: 'You have shared a lot in a short time. Try again later.' });
      if (store.races.length >= limits.maxRaces) return send(res, 503, { error: 'Race sharing is full for now.' });
      const checked = validateRace(body, limits);
      if (checked.error) return send(res, 400, checked);
      let id;
      do { id = randomBytes(6).toString('base64url'); } while (store.races.some((r) => r.id === id) || !RACE_ID.test(id));
      const race = { id, ...checked.race, created: new Date().toISOString(), by: who, ip };
      writeFileSync(store.cardFile(id), checked.png);
      store.races.push(race);
      store.save();
      return send(res, 201, { id, url: raceURL(race) });
    }

    if (req.method === 'POST' && path.startsWith('/api/library/')) {
      const { body, tooLarge } = await readJSON(req);
      if (tooLarge) return send(res, 413, { error: 'Too large.' });
      const device = deviceOf(body);
      if (!device) return send(res, 400, { error: 'Missing install id.' });
      const who = store.hash(`device:${device}`);
      const action = path.slice('/api/library/'.length);

      if (action === 'submit') {
        if (!sharesAllowed('s', ip, who)) return send(res, 429, { error: 'You have shared a lot in a short time. Try again later.' });
        if (store.items.length >= limits.maxItems) return send(res, 503, { error: 'The community shelf is full for now.' });
        const checked = validate(body, tags);
        if (checked.error) return send(res, 400, checked);
        const textHash = store.hash(`text:${checked.item.text.toLowerCase().replace(/\s+/g, ' ')}`);
        if (store.items.some((i) => i.textHash === textHash)) return send(res, 409, { error: 'This prompt is already in the Library.', field: 'text' });
        let id;
        do { id = `c-${randomBytes(4).toString('hex')}`; } while (store.items.some((i) => i.id === id));
        const item = { id, ...checked.item, created: new Date().toISOString(), reviewed: false, hidden: false, by: who, ip, textHash, reports: [] };
        if (!item.test) delete item.test;
        store.items.push(item);
        store.save();
        changed();
        return send(res, 201, { item: publicItem(item, store) });
      }

      const id = typeof body.id === 'string' ? body.id : '';
      if (action === 'vote') {
        if (!/^(c-[0-9a-f]{8}|[a-z0-9]+(-[a-z0-9]+)*)$/.test(id) || id.length > 80) return send(res, 400, { error: 'Unknown item.' });
        if (id.startsWith('c-') && !store.items.some((i) => i.id === id && !i.hidden)) return send(res, 404, { error: 'Unknown item.' });
        if (!store.votes[id] && Object.keys(store.votes).length >= limits.maxItems * 2) return send(res, 503, { error: 'Try again later.' });
        if (!limiter.allow(`v:${ip}`, limits.votesPerHour, HOUR)) return send(res, 429, { error: 'Too many likes. Try again later.' });
        const list = store.votes[id] ?? [];
        const liked = body.like === undefined ? !list.includes(who) : !!body.like;
        store.votes[id] = liked ? [...new Set([...list, who])] : list.filter((h) => h !== who);
        if (store.votes[id].length === 0) delete store.votes[id];
        store.save();
        changed();
        return send(res, 200, { id, liked, votes: store.count(id) });
      }

      const item = store.items.find((i) => i.id === id);
      if (!item) return send(res, 404, { error: 'Unknown item.' });

      if (action === 'report') {
        if (!limiter.allow(`r:${ip}`, limits.reportsPerHour, HOUR)) return send(res, 429, { error: 'Too many reports. Try again later.' });
        const reason = typeof body.reason === 'string' ? body.reason.trim().slice(0, 300) : '';
        item.reports ??= [];
        if (!item.reports.some((r) => r.by === who)) item.reports.push({ by: who, reason, at: new Date().toISOString() });
        if (!item.reviewed && !item.hidden && new Set(item.reports.map((r) => r.by)).size >= limits.reportsToHide) {
          item.hidden = true;
          item.hiddenReason = 'reports';
        }
        store.save();
        changed();
        return send(res, 200, { ok: true });
      }
      if (action === 'delete') {
        if (item.by !== who) return send(res, 403, { error: 'Only the Mac that shared it can take it back.' });
        store.items = store.items.filter((i) => i !== item);
        delete store.votes[id];
        store.save();
        changed();
        return send(res, 200, { ok: true });
      }
      return send(res, 404, { error: 'Not found.' });
    }

    if (path.startsWith('/api/admin/')) {
      if (!isAdmin(req)) return send(res, 401, { error: 'Admin token required.' });
      if (req.method === 'GET' && path === '/api/admin/items') {
        const all = [...store.items].sort((a, b) => (b.reports?.length ?? 0) - (a.reports?.length ?? 0) || b.created.localeCompare(a.created));
        return send(res, 200, { items: all.map((i) => adminItem(i, store)) });
      }
      if (req.method === 'GET' && path === '/api/admin/usage') return send(res, 200, { days: usage.days });
      if (req.method === 'GET' && path === '/api/admin/races') {
        const all = [...store.races].sort((a, b) => b.created.localeCompare(a.created));
        return send(res, 200, { races: all.map((r) => ({ ...publicRace(r), url: raceURL(r) })) });
      }
      const race = path.match(/^\/api\/admin\/races\/([A-Za-z0-9_-]{8})$/);
      if (req.method === 'POST' && race) {
        const found = store.races.find((r) => r.id === race[1]);
        if (!found) return send(res, 404, { error: 'Unknown race.' });
        const { body } = await readJSON(req);
        if (body?.action !== 'delete') return send(res, 400, { error: 'Action must be delete.' });
        store.removeRace(found);
        store.save();
        changed();
        return send(res, 200, { ok: true });
      }
      const match = path.match(/^\/api\/admin\/items\/(c-[0-9a-f]{8})$/);
      if (req.method === 'POST' && match) {
        const item = store.items.find((i) => i.id === match[1]);
        if (!item) return send(res, 404, { error: 'Unknown item.' });
        const { body } = await readJSON(req);
        switch (body?.action) {
          case 'hide': item.hidden = true; item.hiddenReason = 'maintainer'; break;
          case 'show': item.hidden = false; item.hiddenReason = null; item.reports = []; break;
          case 'review': item.reviewed = true; item.hidden = false; item.hiddenReason = null; item.reports = []; break;
          case 'unreview': item.reviewed = false; break;
          case 'delete': store.items = store.items.filter((i) => i !== item); delete store.votes[item.id]; break;
          default: return send(res, 400, { error: 'Action must be hide, show, review, unreview or delete.' });
        }
        store.save();
        changed();
        return send(res, 200, { ok: true });
      }
    }
    return send(res, 404, { error: 'Not found.' });
  }

  // ---------- Library data for the pages ----------

  /** Reviewed items with likes and dates, then visible community items, in the shape render.mjs wants. */
  function library() {
    const index = content.library();
    const day = index.generated ? index.generated.slice(0, 10) : null;
    const reviewed = index.items.map((it, order) => {
      const file = it.path ? `library/${it.path}` : 'library/skills.json';
      return { ...it, order, community: false, reviewed: true, votes: store.count(it.id), created: content.created(file) ?? null, modified: content.modified(file) ?? day };
    });
    const community = store.items.filter((i) => !i.hidden).map((i, order) => ({
      id: i.id, kind: i.kind, title: i.title, summary: i.summary, title_tr: '', summary_tr: '', text: i.text, test: i.test ?? null,
      programs: i.programs, tags: i.tags, author: i.author, lang: i.lang, created: i.created, modified: i.created.slice(0, 10),
      community: true, reviewed: !!i.reviewed, votes: store.count(i.id), order, path: null, skill: null,
    }));
    return { reviewed, community, day };
  }

  function sitemapEntries() {
    const { reviewed, community, day } = library();
    const latest = [day, ...community.map((c) => c.modified)].filter(Boolean).sort().pop() ?? null;
    const pageDay = (name) => content.modified(`site/pages/${name}.html`) ?? (() => {
      try { return new Date(statSync(join(pagesDir, `${name}.html`)).mtimeMs).toISOString().slice(0, 10); } catch { return null; }
    })();
    const both = ['en', 'tr'];
    return [
      { path: '/', langs: both, lastmod: [pageDay('home'), day].filter(Boolean).sort().pop() },
      { path: '/library', langs: both, lastmod: latest },
      { path: '/download', langs: both, lastmod: [pageDay('download'), content.modified('CHANGELOG.md')].filter(Boolean).sort().pop() },
      { path: '/privacy', langs: both, lastmod: pageDay('privacy') },
      { path: '/docs', langs: ['en'], lastmod: content.docSummaries().map((d) => d.modified).filter(Boolean).sort().pop() },
      ...content.docSummaries().map((d) => ({ path: `/docs/${d.slug}`, langs: ['en'], lastmod: d.modified })),
      { path: '/changelog', langs: ['en'], lastmod: content.modified('CHANGELOG.md') },
      ...reviewed.map((it) => ({ path: `/library/${it.id}`, langs: both, lastmod: it.modified })),
      ...community.filter((it) => it.reviewed).map((it) => ({ path: `/library/${it.id}`, langs: both, lastmod: it.modified })),
    ];
  }

  // ---------- pages ----------

  /** Answers a page path. Returns true when it did. */
  function sitePage(req, res, url) {
    const path = url.pathname;
    const redirect = (to, status = 301) => { res.writeHead(status, { ...SECURITY, location: to, 'cache-control': 'public, max-age=3600' }); res.end(); return true; };

    if (path === '/tr') return redirect('/tr/');
    if (path === '/index.html') return redirect('/');
    const legacy = path.match(/^(\/tr)?\/(library|privacy|404)\.html$/);
    if (legacy) return redirect(`${legacy[1] ?? ''}/${legacy[2] === '404' ? '' : legacy[2]}`);
    if (path.length > 1 && path.endsWith('/') && path !== '/tr/') return redirect(path.replace(/\/+$/, '') + url.search);
    const english = path.match(/^\/tr(\/(?:docs|changelog)(?:\/.*)?)$/);
    if (english) return redirect(english[1]);

    const lang = path === '/tr/' || path.startsWith('/tr/') ? 'tr' : 'en';
    const rest = lang === 'tr' ? path.slice(3) || '/' : path;
    if (lang === 'en' && url.searchParams.get('lang') === 'tr' && (rest === '/' || /^\/(library|privacy|download)(\/|$)/.test(rest))) {
      url.searchParams.delete('lang');
      return redirect((rest === '/' ? '/tr/' : `/tr${rest}`) + (url.search || ''), 302);
    }

    const key = `${lang}|${rest}`;
    let entry = null;
    if (rest === '/') {
      entry = cached(key, () => {
        const items = content.library().items;
        const counts = { all: items.length, prompt: 0, race: 0, skill: 0 };
        items.forEach((i) => counts[i.kind]++);
        return htmlEntry(render.home(lang, { version: content.version(), counts }));
      });
    } else if (rest === '/library') {
      const filtered = [...url.searchParams.keys()].length > 0;
      entry = cached(filtered ? null : key, () => {
        const { reviewed, community } = library();
        return htmlEntry(render.libraryList(lang, { reviewed, community, query: url.searchParams }));
      });
    } else if (rest.startsWith('/library/')) {
      const id = rest.slice('/library/'.length);
      if (/^[a-z0-9-]{1,80}$/.test(id)) {
        entry = cached(key, () => {
          const { reviewed, community } = library();
          const it = reviewed.find((i) => i.id === id) ?? community.find((i) => i.id === id);
          if (!it) return null;
          return htmlEntry(render.libraryItem(lang, it), 200, it.community && !it.reviewed ? { 'x-robots-tag': 'noindex' } : {});
        });
      }
    } else if (rest === '/support') {
      // The App Store entry of the iPhone app points here. Until the app is public nothing else does, and search engines leave it alone.
      entry = cached(key, () => htmlEntry(render.simple('support', lang, rest, { css: ['pages'], robots: 'noindex' }), 200, { 'x-robots-tag': 'noindex' }));
    } else if (rest === '/privacy' || rest === '/download') {
      const name = rest.slice(1);
      entry = cached(key, () => htmlEntry(render.simple(name, lang, rest, { css: ['pages'], nav: name === 'download' ? 'download' : null, vars: { version: content.version() ?? '' } })));
    } else if (rest.startsWith('/race/')) {
      const id = rest.slice('/race/'.length);
      if (lang === 'en' && id.endsWith('.png') && RACE_ID.test(id.slice(0, -4))) {
        const race = store.races.find((r) => r.id === id.slice(0, -4));
        const file = race && store.cardFile(race.id);
        if (file && existsSync(file)) {
          return staticFile(req, res, file, { 'cache-control': 'public, max-age=31536000, immutable', 'x-robots-tag': 'noindex' });
        }
      } else if (RACE_ID.test(id)) {
        entry = cached(key, () => {
          const race = store.races.find((r) => r.id === id);
          return race ? htmlEntry(render.race(lang, race), 200, { 'x-robots-tag': 'noindex' }) : null;
        });
      }
    } else if (lang === 'en' && rest === '/docs') {
      entry = cached(key, () => htmlEntry(render.docsIndex()));
    } else if (lang === 'en' && rest.startsWith('/docs/') && DOC_SLUG.test(rest.slice(6))) {
      entry = cached(key, () => {
        const html = render.doc(rest.slice(6));
        return html ? htmlEntry(html) : null;
      });
    } else if (lang === 'en' && rest === '/changelog') {
      entry = cached(key, () => {
        const html = render.changelog();
        return html ? htmlEntry(html) : null;
      });
    } else if (lang === 'en' && rest === '/sitemap.xml') {
      entry = cached(key, () => ({ status: 200, type: TYPES['.xml'], body: Buffer.from(render.sitemap(sitemapEntries())), headers: { 'cache-control': 'public, max-age=3600' } }));
    } else if (lang === 'en' && rest === '/robots.txt') {
      entry = cached(key, () => ({ status: 200, type: TYPES['.txt'], body: Buffer.from(render.robots()), headers: { 'cache-control': 'public, max-age=86400' } }));
    } else if (lang === 'en' && rest === '/js/tr.js') {
      entry = cached(key, () => ({ status: 200, type: TYPES['.js'], body: Buffer.from(render.trScript()), headers: { 'cache-control': url.searchParams.has('v') ? 'public, max-age=31536000, immutable' : 'public, max-age=3600' } }));
    } else {
      return false;
    }
    if (!entry) return notFound(req, res, lang);
    deliver(req, res, entry);
    return true;
  }

  function notFound(req, res, lang) {
    deliver(req, res, cached(`${lang}|404`, () => htmlEntry(render.notFound(lang), 404, { 'cache-control': 'no-cache', 'x-robots-tag': 'noindex' })));
    return true;
  }

  // ---------- static files ----------

  const statics = new Map(); // text files kept in memory with their compressed copies

  /** Sends a file with an ETag, Range support for media, and compression for text. */
  function staticFile(req, res, target, extra = {}) {
    let info;
    try { info = statSync(target); } catch { return false; }
    if (!info.isFile()) return false;
    const type = TYPES[extname(target).toLowerCase()] ?? 'application/octet-stream';
    const etag = `W/"${info.size.toString(36)}-${Math.floor(info.mtimeMs).toString(36)}"`;
    const headers = { ...SECURITY, 'content-type': type, etag, 'last-modified': info.mtime.toUTCString(), ...extra };
    if (COMPRESSIBLE.test(type) && info.size < 2 * 1024 * 1024) {
      let entry = statics.get(target);
      if (!entry || entry.etag !== etag) {
        entry = { status: 200, type, body: readFileSync(target), etag, headers: { 'last-modified': info.mtime.toUTCString() } };
        if (statics.size > 500) statics.clear();
        statics.set(target, entry);
      }
      deliver(req, res, entry, extra);
      return true;
    }
    if (fresh(req, etag)) { res.writeHead(304, headers); res.end(); return true; }
    headers['accept-ranges'] = 'bytes';
    const range = String(req.headers.range ?? '').match(/^bytes=(\d*)-(\d*)$/);
    if (range && (range[1] || range[2])) {
      let start = range[1] ? Number(range[1]) : Math.max(0, info.size - Number(range[2]));
      let end = range[1] && range[2] ? Math.min(Number(range[2]), info.size - 1) : info.size - 1;
      if (start > end || start >= info.size) {
        res.writeHead(416, { ...headers, 'content-range': `bytes */${info.size}` });
        res.end();
        return true;
      }
      res.writeHead(206, { ...headers, 'content-range': `bytes ${start}-${end}/${info.size}`, 'content-length': end - start + 1 });
      if (req.method === 'HEAD') { res.end(); return true; }
      createReadStream(target, { start, end }).pipe(res);
      return true;
    }
    res.writeHead(200, { ...headers, 'content-length': info.size });
    if (req.method === 'HEAD') { res.end(); return true; }
    createReadStream(target).pipe(res);
    return true;
  }

  function file(req, res, url) {
    if (req.method !== 'GET' && req.method !== 'HEAD') return send(res, 405, 'Method not allowed');
    let decoded;
    try { decoded = decodeURIComponent(url.pathname); } catch { return send(res, 400, 'Bad request'); }
    if (decoded.includes('\0')) return send(res, 400, 'Bad request');
    if (decoded === '/admin') {
      res.writeHead(200, { ...SECURITY, 'content-type': TYPES['.html'], 'cache-control': 'no-store', 'x-robots-tag': 'noindex, nofollow' });
      return res.end(req.method === 'HEAD' ? undefined : readFileSync(adminFile));
    }
    if (sitePage(req, res, url)) return;
    const target = resolve(root, `.${decoded}`);
    if (target.startsWith(root + '/') && !decoded.endsWith('.html')) {
      const ext = extname(target).toLowerCase();
      const long = url.searchParams.has('v');
      const cache = long ? 'public, max-age=31536000, immutable' : ext === '.css' || ext === '.js' ? 'public, max-age=3600' : 'public, max-age=86400';
      if (staticFile(req, res, target, { 'cache-control': cache })) return;
    }
    notFound(req, res, decoded.startsWith('/tr/') ? 'tr' : 'en');
  }

  const server = createServer((req, res) => {
    let url;
    try { url = new URL(req.url ?? '/', 'http://site'); } catch { return send(res, 400, 'Bad request'); }
    const path = url.pathname;
    if (path === '/health') return send(res, 200, 'ok\n');
    if (path.startsWith('/api/')) return api(req, res, path).catch(() => send(res, 500, { error: 'Something went wrong.' }));
    try { return file(req, res, url); } catch (err) {
      console.error(err);
      if (!res.headersSent) send(res, 500, 'Something went wrong.');
      else res.end();
    }
  });
  server.listen(port, host);
  server.store = store;
  server.content = content;
  return server;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const env = process.env;
  const server = startServer({
    port: Number(env.PORT ?? 8788), host: env.HOST ?? '127.0.0.1', dataDir: env.DATA_DIR ?? env.STATE_DIRECTORY,
    publicDir: env.PUBLIC_DIR, contentDir: env.CONTENT_DIR, tagsFile: env.TAGS_FILE,
    base: env.PUBLIC_URL || undefined, indexURL: env.INDEX_URL ?? INDEX_URL,
  });
  server.on('listening', () => console.log(`Enterm web on http://${server.address().address}:${server.address().port}`));
}
