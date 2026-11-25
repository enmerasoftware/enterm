#!/usr/bin/env node
// Prints dates.json for the deployed content: when each file the site renders was added and last changed, from git.
// Used by deploy.sh; the server reads it for sitemap <lastmod> and the Library's dateCreated. Zero dependencies.
//   node site/dates.mjs > content/dates.json

import { execFileSync } from 'node:child_process';
import { readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const git = (...args) => execFileSync('git', ['-C', root, ...args], { encoding: 'utf8' }).trim();
const files = [
  'CHANGELOG.md', 'library/index.json', 'library/skills.json',
  ...readdirSync(join(root, 'library', 'prompts')).filter((f) => f.endsWith('.md')).map((f) => `library/prompts/${f}`),
  ...readdirSync(join(root, 'docs')).filter((f) => f.endsWith('.md')).map((f) => `docs/${f}`),
  ...readdirSync(join(root, 'site', 'pages')).filter((f) => f.endsWith('.html')).map((f) => `site/pages/${f}`),
];
const out = {};
for (const file of files) {
  const days = git('log', '--follow', '--format=%cs', '--', file).split('\n').filter(Boolean);
  if (days.length) out[file] = { created: days[days.length - 1], modified: days[0] };
}
process.stdout.write(JSON.stringify(out, null, 1) + '\n');
