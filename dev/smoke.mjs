// Browser smoke test: open the test space in a real SilverBullet and check
// that the widgets render, with the counts test-space/ should give, and no
// Lua errors.
//
//   node dev/smoke.mjs <base-url> [--load]
//
// <base-url> is a SilverBullet serving test-space/ with this checkout's
// Throughline.md as Library/tanekere/Throughline.md, such as
// http://localhost:3000/. With --load the script first writes them there
// itself, over SilverBullet's /.fs/ API; use it on an empty space, as it
// adds files and removes none.
//
// Needs Playwright: `npm i playwright` (with `npx playwright install
// chromium`), or set PLAYWRIGHT to the path of a playwright or
// playwright-core module and CHROME to a Chrome or Chromium executable.
//
// Exits 0 when every check passes, 1 when one fails, 2 on a timeout.

import { readdir, readFile } from 'node:fs/promises';
import { join, relative, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

setTimeout(() => { console.error('timed out'); process.exit(2); }, 120000).unref();

const args = process.argv.slice(2);
const base = args.find(a => !a.startsWith('--'));
if (!base) {
  console.error('usage: node dev/smoke.mjs <base-url> [--load]');
  process.exit(1);
}
const baseUrl = base.endsWith('/') ? base : base + '/';
const repo = join(dirname(fileURLToPath(import.meta.url)), '..');

// What test-space/ renders. Index: 6 project pages; 19 open tasks for
// Focus (every open task outside Library/, except the 4 undated subtasks on
// task pages), 12 of them outside Later and Backlog, which start folded and
// have no rows on the page until opened. Projects/Website: 8 task pages link to it, closed ones
// included. A task page shows the task bar.
const checks = [
  { page: 'index', expect: { '.tl-projects': 1, '.tl-pcard': 6, '.tl-focus': 1, '.tl-task': 12 } },
  { page: 'Projects/Website', expect: { '.tl-board': 1, '.tl-card': 8 } },
  { page: 'Tasks/rerun-load-test', expect: { '.tl-taskbar': 1 } },
];

async function loadSpace() {
  const files = [];
  async function walk(dir) {
    for (const e of await readdir(dir, { withFileTypes: true })) {
      const p = join(dir, e.name);
      if (e.isDirectory()) await walk(p); else files.push(p);
    }
  }
  const space = join(repo, 'test-space');
  await walk(space);
  const lib = 'Library/tanekere/Throughline.md';
  const puts = files.map(f => [relative(space, f).split('\\').join('/'), f]).filter(([p]) => p !== lib);
  puts.push([lib, join(repo, 'Throughline.md')]);
  for (const [path, file] of puts) {
    const url = baseUrl + '.fs/' + path.split('/').map(encodeURIComponent).join('/');
    const res = await fetch(url, { method: 'PUT', body: await readFile(file) });
    if (!res.ok) throw new Error(`PUT ${path}: ${res.status} ${res.statusText}`);
  }
  console.log(`loaded ${puts.length} files into ${baseUrl}`);
}

async function playwright() {
  const tries = process.env.PLAYWRIGHT
    ? [pathToFileURL(process.env.PLAYWRIGHT).href]
    : ['playwright', 'playwright-core'];
  for (const m of tries) {
    try { return await import(m); } catch {}
  }
  throw new Error('Playwright not found: npm i playwright, or set PLAYWRIGHT');
}

// Widget counts and Lua errors on the open page.
function snapshot(page, selectors) {
  return page.evaluate(selectors => ({
    counts: Object.fromEntries(selectors.map(s => [s, document.querySelectorAll(s).length])),
    errors: [...document.querySelectorAll('.sb-lua-error, .sb-lua-directive-error')]
      .map(e => e.textContent.trim().slice(0, 200)),
  }), selectors);
}

function matches(snap, expect) {
  return snap.errors.length === 0 && Object.entries(expect).every(([s, n]) => snap.counts[s] === n);
}

// Open a page and wait for its widgets. Right after the library is loaded
// the first renders can fail with "attempt to index a nil value (global
// 'throughline')" while it syncs, so this reloads every 25 s until the
// counts match or `ms` pass. Reloading sooner can cut the first sync short.
async function check(page, name, expect, ms) {
  const url = baseUrl + name.split('/').map(encodeURIComponent).join('/');
  const until = Date.now() + ms;
  let snap;
  while (Date.now() < until) {
    await page.goto(url, { waitUntil: 'networkidle', timeout: 20000 }).catch(() => {});
    const reload = Math.min(until, Date.now() + 25000);
    while (Date.now() < reload) {
      await page.waitForTimeout(500);
      snap = await snapshot(page, Object.keys(expect));
      if (matches(snap, expect)) return { ok: true, snap };
    }
  }
  return { ok: false, snap };
}

if (args.includes('--load')) await loadSpace();

const { chromium } = await playwright();
const browser = await chromium.launch({
  ...(process.env.CHROME ? { executablePath: process.env.CHROME } : {}),
  args: ['--no-sandbox'],
});
let failed = 0;
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
  const pageErrors = [];
  page.on('pageerror', e => pageErrors.push(String(e).slice(0, 300)));
  for (const [i, c] of checks.entries()) {
    // the first page also waits out the warm-up
    const { ok, snap } = await check(page, c.page, c.expect, i === 0 ? 50000 : 20000);
    if (ok) {
      console.log(`ok   ${c.page} ${JSON.stringify(snap.counts)}`);
    } else {
      failed++;
      console.log(`FAIL ${c.page}\n  want ${JSON.stringify(c.expect)}\n  got  ${JSON.stringify(snap && snap.counts)}`);
      for (const e of (snap && snap.errors) || []) console.log(`  lua error: ${e}`);
    }
  }
  for (const e of pageErrors) console.log(`  page error: ${e}`);
} finally {
  await browser.close();
}
console.log(failed ? `${failed} of ${checks.length} pages failed` : `${checks.length} pages ok`);
process.exit(failed ? 1 : 0);
