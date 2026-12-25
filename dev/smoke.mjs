// Browser smoke test: open the test space in a real SilverBullet and check
// that the widgets render, with the counts test-space/ should give, and no
// Lua errors. Then open a project card, a board card and a task panel, and
// change a task from its row in Focus and put it back.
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
  const puts = files.map(f => [relative(space, f).split('\\').join('/'), f]);
  puts.push(['Library/tanekere/Throughline.md', join(repo, 'Throughline.md')]);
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

// Opens what is folded: a card builds its body only then, so a Lua error in
// there shows in no count above. A failed card takes its whole widget along.
const openSteps = [
  ['Overview: a project card opens with its latest update', async page => {
    const card = page.locator('.tl-pcard[data-project="Projects/Website"]');
    await card.locator('.tl-pcard-line').click();
    await card.locator('.tl-update-text', { hasText: 'critical path' }).waitFor({ timeout: 5000 });
    await page.waitForTimeout(1000);
    if (await page.locator('.tl-pcard').count() !== 6) throw new Error('the overview is gone');
    await card.locator('.tl-pcard-line').click();
  }],
  ['Board: a card opens with its form', async page => {
    await goTo(page, 'Projects/Website', '.tl-card');
    const card = page.locator('.tl-card[data-page="Tasks/about-page"]');
    await card.locator('summary').click();
    await card.locator('.tl-card-body .tl-date').first().waitFor({ timeout: 5000 });
    await page.waitForTimeout(1000);
    if (await page.locator('.tl-card').count() !== 8) throw new Error('the board is gone');
    await card.locator('summary').click();
  }],
  ['Task list: a click on a link\'s icon opens the task panel', async page => {
    await page.locator('.cm-line .sb-wiki-link[data-tl-state][href="Tasks/about-page"]').click({ position: { x: 6, y: 8 } });
    await page.locator('.tl-pop .tl-pop-title', { hasText: 'write the about page' }).waitFor({ timeout: 5000 });
    await page.keyboard.press('Escape');
    await goTo(page, 'index', '.tl-focus .tl-task');
  }],
];

// Changes "write the about page" from its row in Focus and puts it back, on
// the index page as the checks above left it. Focus gets its rows and its one
// click handler through SilverBullet's list, which no unit test reaches.
const focusSteps = [
  ['Focus: a click on a row\'s icon opens the task panel', async page => {
    await page.locator('.tl-task', { hasText: 'write the about page' }).locator('.sb-nav-icon').click();
    await page.locator('.tl-pop').waitFor({ timeout: 5000 });
  }],
  ['Focus: the row moves to Doing after a state change', async page => {
    await page.locator('.tl-pop-state[data-state="DOING"]').click();
    await focusRowIn(page, 'doing');
  }],
  // changed while no Focus list is on the page: the list first shows the rows
  // it had, then has to load them again
  ['Focus: a list that comes back shows a change made elsewhere', async page => {
    await goTo(page, 'Projects/Website', '.tl-board');
    await page.evaluate(async () => {
      const call = (name, ...a) => client.clientSystem.localSyscall(name, a);
      const text = await call('space.readPage', 'Tasks/about-page');
      if (!text.includes('- [DOING] ')) throw new Error('the state was not written');
      await call('space.writePage', 'Tasks/about-page', text.replace('- [DOING] ', '- [ ] '));
    });
    await page.waitForTimeout(2000);
    await goTo(page, 'index', '.tl-focus .tl-task');
    await focusRowIn(page, 'today');
  }],
];
// SilverBullet says that tasks changed only once it has indexed every page that
// waits for it: a second, but up to ten were seen while pages kept being written.
const focusRowIn = (page, section) =>
  page.locator(`.tl-task[data-path^="${section}"]`, { hasText: 'write the about page' }).waitFor({ timeout: 30000 });
async function goTo(page, name, selector) {
  await page.evaluate(path => { void client.navigate({ path }); }, name + '.md');
  await page.locator(selector).first().waitFor({ timeout: 10000 });
}

const steps = [...openSteps, ...focusSteps];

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
  // an error in an event handler shows in the console only
  let luaErrors = [];
  page.on('console', m => {
    if (m.type() === 'error' && /lua|attempt to/i.test(m.text())) luaErrors.push(m.text().slice(0, 300));
  });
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
  const index = await check(page, 'index', checks[0].expect, 20000);
  luaErrors = []; // those of the warm-up
  for (const [name, run] of index.ok ? steps : []) {
    try {
      await run(page);
      if (luaErrors.length) throw new Error('Lua error in the console');
      console.log(`ok   ${name}`);
    } catch (e) {
      failed++;
      console.log(`FAIL ${name}\n  ${String(e).split('\n')[0]}`);
      for (const l of luaErrors) console.log(`  ${l}`);
      break;
    }
  }
  for (const e of pageErrors) console.log(`  page error: ${e}`);
} finally {
  await browser.close();
}
console.log(failed ? `${failed} checks failed` : `${checks.length} pages and ${steps.length} steps ok`);
process.exit(failed ? 1 : 0);
