# enterm.enmeraapps.com

The website, the Library's community shelf and shared race results, served by one small Node server with no dependencies. Every page is rendered on the server, in English at `/…` and in Turkish at `/tr/…`.

| Path | What |
|---|---|
| `server.mjs` | Routes, the JSON API, caching (pages kept in memory until something they show changes), ETag and gzip/brotli; data in `data.json`, the usage totals in `usage.json`, plus race card images (`$STATE_DIRECTORY`, `DATA_DIR`) |
| `render.mjs` | Builds the pages: layout, titles and descriptions, canonical and `hreflang` links, Open Graph tags, JSON-LD, the Library list and item pages, race pages, docs, changelog, sitemap |
| `content.mjs` | Reads what the pages are made from: `library/index.json` (also refreshed from GitHub every 10 minutes; the newer wins), `docs/*.md`, `CHANGELOG.md`, `dates.json`. The site's copy of the docs and changelog leaves the phone out |
| `markdown.mjs` | A small Markdown renderer for the docs and changelog; everything is escaped |
| `pages/` | Page templates in English: `layout.html` (head, header, footer) and `home`, `library`, `privacy`, `support`, `download`, `404` |
| `i18n/tr.json` | The Turkish strings: the server fills `data-i18n="key"` (content) and `data-i18n-attr="attr:key"` (attribute) with them; the browser gets the same table as `/js/tr.js` on Turkish pages |
| `public/` | Static files: `css/`, `js/` (`site.js` shared, `home.js`, `library.js`), `img/` |
| `admin.html` | `/admin`: review, hide or delete community items, copy one as a `library/prompts/` file; list and delete shared races; the usage totals |
| `rules.mjs`, `TAGS.md` | Links to `library/scripts/rules.mjs` and `library/TAGS.md`: the same checks and tags as the reviewed shelf |
| `dates.mjs` | Writes `dates.json` (added and last changed day of each content file, from git) for `deploy.sh` |
| `install.sh` | On the server, as root: installs to `/opt/enterm-web`, the `enterm-web` systemd unit and the nginx directives |
| `deploy.sh` | From a Mac: runs the tests, gathers `content/` (Library index, docs, changelog, dates), copies everything over SSH and runs `install.sh` |

## Pages

| Path | What |
|---|---|
| `/`, `/tr/` | Home: SoftwareApplication and FAQPage JSON-LD |
| `/library`, `/tr/library` | Every reviewed and visible community item, rendered on the server; `?q=&kind=&program=&tag=&shelf=&sort=` filter it (also without JavaScript) and `library.js` filters in place |
| `/library/<id>`, `/tr/library/<id>` | One item: full prompt with Copy, **Open in Enterm** (`enterm://library/<id>`), CreativeWork and BreadcrumbList JSON-LD. Unreviewed community items are `noindex`; hidden or unknown ids are 404 |
| `/race/<id>`, `/tr/race/<id>` | A shared race: standings, times, lines, tests, the card. `noindex` |
| `/race/<id>.png` | The race's card image, cached for a year |
| `/download`, `/tr/download` | DMG, Homebrew, requirements |
| `/privacy`, `/tr/privacy` | What the site and its services keep |
| `/support`, `/tr/support` | Help and contact for the iPhone app's App Store entry; not linked and not indexed until the app is public |
| `/docs`, `/docs/<page>` | `docs/*.md` (race, timeline, library, design-check, mcp, faq, troubleshooting, architecture), English only; `/tr/docs…` redirects here |
| `/changelog` | `CHANGELOG.md`, English only |
| `/sitemap.xml`, `/robots.txt` | Made by the server: pages in both languages with `xhtml:link` alternates, docs, reviewed Library items with `lastmod` |

`/tr` and paths with a trailing slash redirect to their canonical form; the old `/library.html`, `/privacy.html` and `?lang=tr` links redirect too. The EN/TR switch is a link between the two pages; there is no automatic redirect by browser language.

## API

| Request | Answer |
|---|---|
| `GET /api/library/community?sort=top\|new` | `{items}`: visible community items |
| `GET /api/library/votes` | `{votes: {id: count}}` for every liked item, reviewed ones too |
| `POST /api/library/submit` | `{kind, title, summary, text, test?, programs, tags, author, lang, device}` → `201 {item}`, `400 {error, field}`, `409`, `429` |
| `POST /api/library/vote` | `{id, device, like?}` → `{id, liked, votes}` |
| `POST /api/library/report` | `{id, device, reason}`; three Macs hide an unreviewed item |
| `POST /api/library/delete` | `{id, device}`: only the Mac that shared it |
| `POST /api/race/share` | `{device, lang, task, test, entrants: [{program, place, seconds, files, insertions, deletions, tests, winner}], card}` → `201 {id, url}`, `400 {error, field}`, `413`, `429` |
| `POST /api/race/delete` | `{id, device}`: only the Mac that shared it |
| `POST /api/usage` | `{app: mac\|iphone, version, used: [part], week, month, first}` → `200`, `400`, `429`: added to that day's totals (UTC), the report is not kept |
| `GET /api/admin/usage` | With the admin token: `{days: {day: {mac, iphone}}}`, the totals |
| `GET /api/admin/items`, `POST /api/admin/items/<id>` | With `Authorization: Bearer <admin-token>`; actions `hide`, `show`, `review`, `unreview`, `delete` |
| `GET /api/admin/races`, `POST /api/admin/races/<id>` | With the admin token; action `delete` |

A race share has two or three entrants, each of `claude`, `codex`, `gemini` once; `place` is a whole number from 1 or `null` (did not finish), `seconds` a number or `null`, `files`/`insertions`/`deletions` whole numbers, `tests` `passed`, `failed` or `null`, at most one `winner`. `task` is 3 to 300 characters and `test` one line of at most 200, both checked like Library shares (`rules.mjs`). `card` is a base64 PNG of at most 600 KB, stored as a file next to the data, not in it. The answer's `url` is `<PUBLIC_URL>/race/<id>`, or `/tr/race/<id>` when `lang` is `tr`.

`device` is the random id the app makes once per Mac. The server keeps only salted hashes of it and of the client address. Limits: five shares an hour and twenty a day per Mac and per address (Library shares and race shares counted apart); 300 likes and 30 reports an hour per address.

## Run and test

```bash
node site/server.mjs            # http://127.0.0.1:8788, data in site/.data, content from the repository
node --test site/
```

Settings: `PORT`, `HOST`, `DATA_DIR`, `PUBLIC_DIR`, `CONTENT_DIR`, `PUBLIC_URL` (default `https://enterm.enmeraapps.com`, used in canonical links and share URLs), `INDEX_URL` (empty turns the GitHub refresh off), `TAGS_FILE`.

The app reads `https://enterm.enmeraapps.com`; `ENTERM_LIBRARY_SERVER=http://localhost:8788` points a test copy at a local server.

## Deploy

nginx sends WebSocket upgrades to the relay (`relay/`, port 8787) and everything else here (port 8788); `install.sh` writes that into the domain's Plesk directives (request bodies up to 1 MB, for race cards; no access log for `/api/usage`), backing up the old ones and rolling back if `nginx -t` fails. The admin token is created on first start in `/var/lib/enterm-web/admin-token`.

```bash
site/deploy.sh   # reads SITE_HOST and SITE_PORT from ~/.config/enterm/site.env
```
