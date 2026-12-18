'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const api = require('./app.js');
const { createServer, isPublicSource, listSources } = require('./server.cjs');
const sandbox = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname, 'data.js'), 'utf8'), sandbox);
const pages = sandbox.PSALM_DOCS.pages;
const index = api.buildIndex(pages);
const read = file => fs.readFileSync(path.join(__dirname, file), 'utf8');

test('reference has substantive guides and all promised API pages', () => {
  const ids = pages.map(page => page.id);
  for (const id of ['overview', 'quickstart', 'architecture', 'loader', 'modules', 'addons', 'net', 'commands', 'chat', 'options', 'syncvars', 'jobs', 'inventory', 'locale', 'ui', 'logging', 'database']) assert.ok(ids.includes(id), id);
  assert.equal(new Set(ids).size, ids.length);
  for (const page of pages) {
    assert.ok(page.description.length > 30, page.id);
    assert.ok(page.sections.length >= 2, page.id);
    assert.ok(api.renderPage(page, pages).length > 1500, page.id);
    const anchors = page.sections.flatMap(section => [section.id, ...section.blocks.filter(block => block.type === 'method').map(block => block.id)]);
    assert.equal(anchors.length, new Set(anchors).size, `${page.id}: duplicate anchor`);
  }
});

test('every reference links to an existing source in the final architecture', () => {
  for (const page of pages) {
    assert.ok(fs.statSync(path.resolve(__dirname, '..', 'gamemode', page.source)).isFile(), page.source);
    assert.ok(!page.source.includes('psalm/'), page.source);
  }
});

test('rendered internal links and search results resolve, including method anchors', () => {
  const routes = new Map(pages.map(page => [page.id, new Set(page.sections.flatMap(section => [section.id, ...section.blocks.filter(block => block.type === 'method').map(block => block.id)]))]));
  const hashes = [...index.map(entry => entry.href)];
  for (const page of pages) for (const match of api.renderPage(page, pages).matchAll(/href="(#[^"]+)"/g)) hashes.push(match[1]);
  for (const hash of hashes) {
    const { pageId, anchor } = api.parseRoute(hash);
    assert.ok(routes.has(pageId), hash);
    if (anchor) assert.ok(routes.get(pageId).has(anchor), hash);
  }
  assert.ok(hashes.includes('#net/hook'));
});

test('routes support home, anchors, encoded characters and malformed hashes safely', () => {
  assert.deepEqual(api.parseRoute(''), { pageId: 'overview', anchor: '' });
  assert.deepEqual(api.parseRoute('#net/hook'), { pageId: 'net', anchor: 'hook' });
  assert.deepEqual(api.parseRoute('#/net/hook'), { pageId: 'net', anchor: 'hook' });
  assert.deepEqual(api.parseRoute('#net/%68ook'), { pageId: 'net', anchor: 'hook' });
  assert.equal(api.parseRoute('#%E0%A4%A').pageId, 'not-found');
});

test('search indexes real methods, Russian descriptions and realm-specific overloads', () => {
  assert.equal(api.search(index, 'Psalm.Net:Hook')[0].href, '#net/hook');
  assert.equal(api.search(index, 'PSALM.NET:HOOK')[0].href, '#net/hook');
  assert.ok(api.search(index, 'профессии').some(entry => entry.pageId === 'jobs'));
  assert.ok(api.search(index, 'синхронизации').some(entry => entry.pageId === 'syncvars'));
  const starts = api.search(index, 'Psalm.Net:Start');
  assert.ok(starts.some(entry => entry.realm === 'server'));
  assert.ok(starts.some(entry => entry.realm === 'client'));
  assert.ok(api.search(index, 'false').length > 0);
});

test('search is literal, multi-token, deterministic, limited, and handles no results', () => {
  assert.equal(api.search(index, '[nonexistent.*').length, 0);
  assert.equal(api.search(index, 'совсемнесуществующееслово').length, 0);
  assert.ok(api.search(index, 'сервер клиент').length > 0);
  assert.ok(api.search(index, 'Psalm', 3).length <= 3);
  assert.deepEqual(api.search(index, 'Psalm'), api.search(index, 'Psalm'));
  assert.equal(api.search(index, '').length, 8);
  assert.equal(api.normalize('  Ещё  '), 'еще');
});

test('code rendering escapes HTML without changing copied source', () => {
  const source = '-- comment <script>\nlocal value = "<img src=x>"\nreturn 12';
  const html = api.highlightCode(source);
  assert.ok(!html.includes('<script>'));
  assert.ok(!html.includes('<img'));
  assert.ok(html.includes('token-comment'));
  assert.ok(html.includes('token-string'));
  assert.ok(html.includes('token-keyword'));
  assert.ok(html.includes('token-number'));
  const decode = value => value.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&amp;/g, '&');
  assert.equal(decode(html.replace(/<[^>]+>/g, '')), source);
  assert.equal(api.escapeHTML('<>&"\''), '&lt;&gt;&amp;&quot;&#39;');
});

test('all method badges have known realms and source symbol evidence', () => {
  let count = 0;
  for (const page of pages) {
    let source = fs.readFileSync(path.resolve(__dirname, '..', 'gamemode', page.source), 'utf8');
    if (page.id === 'ui') source += fs.readFileSync(path.resolve(__dirname, '..', 'gamemode/framework/ui/controls/cl_button.lua'), 'utf8');
    for (const section of page.sections) for (const block of section.blocks) if (block.type === 'method') {
      count++;
      assert.ok(['shared', 'server', 'client'].includes(block.realm));
      const symbol = block.signature.slice(0, block.signature.indexOf('(')).split(/[:.]/).at(-1);
      assert.ok(source.includes(symbol), `${page.id}: missing ${symbol}`);
      assert.ok(block.description.length > 25, block.signature);
      assert.ok(block.returns);
    }
  }
  assert.ok(count >= 65, `only ${count} method entries`);
});

test('entry is file-protocol safe and dependency-free with correct script order', () => {
  const html = read('index.html');
  assert.match(html, /<html lang="ru">/);
  assert.match(html, /name="viewport"/);
  assert.ok(html.indexOf('src="data.js"') < html.indexOf('src="app.js"'));
  assert.ok(!/type="module"|https?:\/\//.test(html));
  assert.ok(!/\bfetch\s*\(|XMLHttpRequest|import\s*\(/.test(read('app.js') + read('data.js')));
  for (const match of html.matchAll(/(?:src|href)="([^"#][^"]*)"/g)) assert.ok(fs.existsSync(path.resolve(__dirname, match[1].split('?')[0])), match[1]);
});

test('source links open the local code viewer in a separate tab, with safe source loading', () => {
  const html = read('index.html'), app = read('app.js');
  const viewer = read('source.html'), js = read('source.js'), css = read('source.css');
  assert.match(html, /id="source-link"[^>]+target="_blank"/);
  assert.match(html, /source\.html\?file=/);
  assert.match(viewer, /<html lang="ru" data-theme="dark">/);
  assert.match(app, /source\.html\?file=\$\{encodeURIComponent/);
  assert.match(app, /target = '_blank'/);
  assert.match(viewer, /id="theme-toggle"/);
  assert.match(js, /setTheme\(/);
  assert.match(js, /fetch\('\/api\/files'\)/);
  assert.match(js, /fetch\(`\/api\/source\?file=/);
  assert.match(js, /allowedFiles\.has\(file\)/);
  assert.match(js, /highlightLua\(source\)/);
  assert.match(css, /data-theme="light"/);
  assert.match(css, /color-scheme:\s*dark/);
  assert.match(viewer, /id="file-tree"/);
  assert.match(viewer, /id="tabs"/);
  assert.match(js, /role="tab"/);
});

test('source server exposes a filtered file list and denies direct or private source access', async () => {
  const files = listSources();
  assert.ok(files.includes('framework/core/sh_net.lua'));
  assert.ok(!files.some(file => /(?:^|\/)config\/|sv_db|\.spec\.lua$|_test\.lua$|secret|credential/i.test(file)));
  assert.equal(isPublicSource('schema/config/sv_db.lua'), false);
  assert.equal(isPublicSource('schema/config/sh_config.lua'), false);
  assert.equal(isPublicSource('../README.md'), false);
  const server = createServer();
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    const listing = await fetch(`${base}/api/files`).then(response => response.json());
    assert.deepEqual(listing, files);
    assert.equal((await fetch(`${base}/api/source?file=framework/core/sh_net.lua`)).status, 200);
    assert.equal((await fetch(`${base}/api/source?file=schema/config/sv_db.lua`)).status, 403);
    assert.equal((await fetch(`${base}/gamemode/schema/config/sv_db.lua`)).status, 404);
  } finally {
    await new Promise((resolve, reject) => server.close(error => error ? reject(error) : resolve()));
  }
});

test('accessible controls, reduced motion, keyboard and clipboard fallbacks are present', () => {
  const html = read('index.html'), js = read('app.js'), css = read('styles.css');
  for (const selector of ['search-open', 'search-dialog', 'search-input', 'search-results', 'nav-toggle', 'navigation', 'main', 'outline', 'announcement']) assert.ok(html.includes(`id="${selector}"`));
  assert.match(html, /<dialog[^>]+aria-labelledby/);
  assert.match(html, /aria-expanded="false"/);
  assert.match(html, /aria-live="polite"/);
  assert.match(html, /class="skip-link"/);
  assert.match(css, /prefers-reduced-motion/);
  assert.match(css, /focus-visible/);
  assert.match(css, /max-width:760px/);
  assert.match(js, /ArrowDown/);
  assert.match(js, /Escape/);
  assert.match(js, /navigator\.clipboard/);
  assert.match(js, /execCommand\('copy'\)/);
});