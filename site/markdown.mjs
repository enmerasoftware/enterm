// A small Markdown to HTML renderer for the docs and the changelog. Zero dependencies.
//
// Supports headings (with GitHub-style ids), paragraphs, nested lists, tables, fenced code, block quotes, rules,
// inline code, links (inline, reference and <autolinks>), bold and italic. Raw HTML is never passed through:
// everything is escaped. Mermaid blocks are left out. Links go through `link(href)` so callers can rewrite them;
// only http(s), mailto, relative paths and #anchors are kept as links.

export function esc(s) {
  return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

function unesc(s) {
  return s.replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
}

/** The id GitHub gives a heading: lower case, punctuation dropped, spaces to dashes. */
export function slugify(text) {
  return text.trim().toLowerCase().replace(/[^\p{L}\p{N}\s_-]/gu, '').replace(/\s/g, '-');
}

const SAFE_URL = /^(https?:\/\/|mailto:|#|\/|\.{0,2}\/?[A-Za-z0-9_.-])/;

/**
 * Renders Markdown. Options:
 *   link(href)    returns the href to use, or null to drop the link and keep its text
 *   shiftHeadings adds to every heading level (0 keeps them)
 * Returns { html, title, headings: [{level, text, id}] }.
 */
export function renderMarkdown(src, { link = (h) => h, shiftHeadings = 0 } = {}) {
  const lines = String(src).replace(/\r\n?/g, '\n').replace(/\t/g, '    ').split('\n');
  const refs = {};
  const body = [];
  let fence = null;
  for (const line of lines) {
    if (/^\s*(```|~~~)/.test(line)) fence = fence ? null : line.trim().slice(0, 3);
    const ref = !fence && line.match(/^ {0,3}\[([^\]]+)\]:\s*(\S+)\s*$/);
    if (ref) refs[ref[1].toLowerCase()] = ref[2];
    else body.push(line);
  }
  const ctx = { link, refs, ids: new Map(), headings: [], shift: shiftHeadings };
  const html = blocks(body, ctx);
  const first = ctx.headings.find((h) => h.level === 1 + shiftHeadings);
  return { html, title: first ? first.text : null, headings: ctx.headings };
}

function safeHref(raw, ctx) {
  const href = raw.trim();
  if (!SAFE_URL.test(href) || /^\s*(javascript|data|vbscript):/i.test(href)) return null;
  return ctx.link(href);
}

// ---------- inline ----------

export function inline(text, ctx) {
  const keep = [];
  const hold = (html) => `\u0000${keep.push(html) - 1}\u0000`;
  let s = text;
  s = s.replace(/(`+)([\s\S]*?[^`])\1(?!`)/g, (_, __, code) => hold(`<code>${esc(code.trim() || code)}</code>`));
  s = s.replace(/\\([\\`*_{}\[\]()#+\-.!|<>~])/g, (_, ch) => hold(esc(ch)));
  s = s.replace(/<((?:https?:\/\/|mailto:)[^\s<>]+)>/g, (_, url) => {
    const href = safeHref(url, ctx);
    return hold(href ? `<a href="${esc(href)}">${esc(url)}</a>` : esc(url));
  });
  s = esc(s);
  // [text](url "title") and ![alt](src): images become plain links.
  s = s.replace(/!?\[((?:[^\[\]]|\[[^\[\]]*\])*)\]\(\s*([^\s()]+(?:\([^\s()]*\))?[^\s()]*)(?:\s+&quot;[^]*?&quot;)?\s*\)/g, (_, label, url) => {
    const href = safeHref(unesc(url), ctx);
    const inner = emphasis(label);
    return href ? hold(`<a href="${esc(href)}">${inner}</a>`) : hold(inner);
  });
  // [text][ref], [text][] and [ref]
  s = s.replace(/\[((?:[^\[\]]|\[[^\[\]]*\])+)\](?:\[([^\]]*)\])?/g, (m, label, ref) => {
    const key = unesc(ref || label).toLowerCase();
    if (!(key in ctx.refs)) return m;
    const href = safeHref(ctx.refs[key], ctx);
    const inner = emphasis(label);
    return href ? hold(`<a href="${esc(href)}">${inner}</a>`) : hold(inner);
  });
  s = emphasis(s);
  for (let i = 0; i < 3 && s.includes('\u0000'); i++) s = s.replace(/\u0000(\d+)\u0000/g, (_, n) => keep[+n]);
  return s;
}

function emphasis(s) {
  return s
    .replace(/\*\*(?=\S)([\s\S]*?\S)\*\*/g, '<strong>$1</strong>')
    .replace(/(^|[^\p{L}\p{N}_])__(?=\S)([\s\S]*?\S)__(?![\p{L}\p{N}_])/gu, '$1<strong>$2</strong>')
    .replace(/(^|[^*\p{L}\p{N}])\*(?=[^\s*])([^*]*?[^\s*])\*(?![*\p{L}\p{N}])/gu, '$1<em>$2</em>')
    .replace(/(^|[^\p{L}\p{N}_])_(?=\S)([^_]*?\S)_(?![\p{L}\p{N}_])/gu, '$1<em>$2</em>');
}

function plain(html) {
  return unesc(html.replace(/<[^>]+>/g, ''));
}

// ---------- blocks ----------

const LIST_ITEM = /^( *)([-*+]|\d{1,9}[.)])( +|$)(.*)$/;
const TABLE_SEP = /^ *\|? *:?-+:? *(\| *:?-+:? *)*\|? *$/;
const HEADING = /^ {0,3}(#{1,6})\s+(.*?)(?:\s+#+)?\s*$/;
const RULE = /^ {0,3}((\*\s*){3,}|(-\s*){3,}|(_\s*){3,})$/;
const FENCE = /^( *)(```+|~~~+)\s*([\w+-]*)/;

function startsBlock(line, next) {
  return HEADING.test(line) || RULE.test(line) || FENCE.test(line) || /^ {0,3}>/.test(line) || LIST_ITEM.test(line)
    || (line.trim().startsWith('|') && next !== undefined && TABLE_SEP.test(next));
}

function blocks(lines, ctx) {
  const out = [];
  let i = 0;
  while (i < lines.length) {
    const line = lines[i];
    if (!line.trim()) { i++; continue; }

    const fence = line.match(FENCE);
    if (fence) {
      const close = new RegExp(`^ *${fence[2][0] === '`' ? '`' : '~'}{${fence[2].length},}\\s*$`);
      const code = [];
      i++;
      while (i < lines.length && !close.test(lines[i])) code.push(lines[i++].slice(Math.min(fence[1].length, lines[i - 1].search(/\S|$/))));
      i++;
      if (fence[3].toLowerCase() === 'mermaid') continue;
      out.push(`<pre class="md-code"${fence[3] ? ` data-lang="${esc(fence[3])}"` : ''}><code>${esc(code.join('\n'))}</code></pre>`);
      continue;
    }

    const heading = line.match(HEADING);
    if (heading) {
      const level = Math.min(6, heading[1].length + ctx.shift);
      const html = inline(heading[2], ctx);
      const text = plain(html);
      let id = slugify(text);
      const seen = ctx.ids.get(id) ?? 0;
      ctx.ids.set(id, seen + 1);
      if (seen) id = `${id}-${seen}`;
      ctx.headings.push({ level, text, id });
      out.push(`<h${level} id="${esc(id)}">${html}</h${level}>`);
      i++;
      continue;
    }

    if (RULE.test(line)) { out.push('<hr>'); i++; continue; }

    if (/^ {0,3}>/.test(line)) {
      const quote = [];
      while (i < lines.length && lines[i].trim() && /^ {0,3}>/.test(lines[i])) quote.push(lines[i++].replace(/^ {0,3}> ?/, ''));
      out.push(`<blockquote>${blocks(quote, ctx)}</blockquote>`);
      continue;
    }

    if (line.trim().startsWith('|') && i + 1 < lines.length && TABLE_SEP.test(lines[i + 1])) {
      const cells = (row) => {
        const parts = [];
        let cur = '', code = false;
        const s = row.trim().replace(/^\|/, '').replace(/\|$/, '');
        for (let k = 0; k < s.length; k++) {
          const ch = s[k];
          if (ch === '\\' && s[k + 1] === '|') { cur += '|'; k++; continue; }
          if (ch === '`') code = !code;
          if (ch === '|' && !code) { parts.push(cur.trim()); cur = ''; continue; }
          cur += ch;
        }
        parts.push(cur.trim());
        return parts;
      };
      const head = cells(line);
      const align = cells(lines[i + 1]).map((c) => (c.startsWith(':') && c.endsWith(':') ? 'center' : c.endsWith(':') ? 'right' : null));
      const attr = (k) => (align[k] ? ` style="text-align:${align[k]}"` : '');
      i += 2;
      const rows = [];
      while (i < lines.length && lines[i].trim().startsWith('|')) rows.push(cells(lines[i++]));
      out.push(`<div class="md-table" tabindex="0"><table><thead><tr>${head.map((c, k) => `<th${attr(k)}>${inline(c, ctx)}</th>`).join('')}</tr></thead>`
        + `<tbody>${rows.map((r) => `<tr>${head.map((_, k) => `<td${attr(k)}>${inline(r[k] ?? '', ctx)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`);
      continue;
    }

    const item = line.match(LIST_ITEM);
    if (item) {
      const [html, next] = list(lines, i, ctx);
      out.push(html);
      i = next;
      continue;
    }

    const para = [];
    while (i < lines.length && lines[i].trim() && !(para.length && startsBlock(lines[i], lines[i + 1]))) para.push(lines[i++].trim());
    out.push(`<p>${inline(para.join('\n'), ctx)}</p>`);
  }
  return out.join('\n');
}

function list(lines, start, ctx) {
  const first = lines[start].match(LIST_ITEM);
  const indent = first[1].length;
  const ordered = /\d/.test(first[2]);
  const items = [];
  let i = start;
  let loose = false;
  while (i < lines.length) {
    const m = lines[i].match(LIST_ITEM);
    if (!m || m[1].length !== indent || /\d/.test(m[2]) !== ordered) break;
    const width = m[1].length + m[2].length + Math.max(1, Math.min(4, m[3].length));
    const body = [m[4]];
    i++;
    let blank = false;
    while (i < lines.length) {
      const l = lines[i];
      if (!l.trim()) { blank = true; body.push(''); i++; continue; }
      const lead = l.search(/\S/);
      if (lead >= width || (lead > indent && LIST_ITEM.test(l))) { body.push(l.slice(Math.min(lead, width))); blank = false; i++; continue; }
      if (!blank && lead > indent - 1 && !LIST_ITEM.test(l) && !startsBlock(l, lines[i + 1])) { body.push(l.trim()); i++; continue; }
      break;
    }
    while (body.length && !body[body.length - 1].trim()) body.pop();
    if (body.includes('')) loose = true;
    items.push(body);
    if (blank && !(lines[i] || '').match(LIST_ITEM)) break;
  }
  const start1 = ordered ? parseInt(first[2], 10) : 1;
  const html = items.map((body) => {
    let inner = blocks(body, ctx);
    if (!loose) inner = inner.replace(/^<p>([\s\S]*?)<\/p>/, '$1');
    return `<li>${inner}</li>`;
  }).join('');
  const tag = ordered ? 'ol' : 'ul';
  return [`<${tag}${ordered && start1 !== 1 ? ` start="${start1}"` : ''}>${html}</${tag}>`, i];
}
