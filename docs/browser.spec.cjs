'use strict';

// Optional live browser checks. No npm packages: Node's HTTP, fetch, WebSocket
// and a locally installed Chromium/Edge implement the DevTools connection.
// Run: node <absolute path>/docs/browser.spec.cjs --browser <browser.exe>
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { createServer } = require('./server.cjs');

const root = path.resolve(__dirname, '..');
const args = process.argv.slice(2);
const option = name => {
  const index = args.indexOf(name);
  return index < 0 ? undefined : args[index + 1];
};
const browser = option('--browser') || process.env.PSALM_BROWSER;
const delay = ms => new Promise(resolve => setTimeout(resolve, ms));

class DevTools {
  constructor(url) {
    this.socket = new WebSocket(url);
    this.nextId = 0;
    this.pending = new Map();
    this.ready = new Promise((resolve, reject) => {
      this.socket.addEventListener('open', resolve, { once: true });
      this.socket.addEventListener('error', reject, { once: true });
    });
    this.socket.addEventListener('message', event => {
      const message = JSON.parse(event.data);
      const pending = this.pending.get(message.id);
      if (!pending) return;
      this.pending.delete(message.id);
      clearTimeout(pending.timeout);
      if (message.error) pending.reject(new Error(message.error.message));
      else pending.resolve(message.result);
    });
  }
  async send(method, params = {}) {
    await this.ready;
    const id = ++this.nextId;
    return new Promise((resolve, reject) => {
      const timeout = setTimeout(() => {
        this.pending.delete(id);
        reject(new Error(`DevTools timeout: ${method}`));
      }, 30000);
      this.pending.set(id, { resolve, reject, timeout });
      this.socket.send(JSON.stringify({ id, method, params }));
    });
  }
  async evaluate(expression) {
    const result = await this.send('Runtime.evaluate', {
      expression, returnByValue: true, awaitPromise: true, userGesture: true,
    });
    if (result.exceptionDetails) {
      throw new Error(result.exceptionDetails.exception?.description || result.exceptionDetails.text);
    }
    return result.result.value;
  }
  async waitFor(expression) {
    for (let i = 0; i < 100; i++) {
      if (await this.evaluate(expression)) return;
      await delay(50);
    }
    throw new Error(`Browser condition timed out: ${expression}`);
  }
  close() { this.socket.close(); }
}

async function main() {
  assert(browser && fs.existsSync(browser), 'Set --browser or PSALM_BROWSER to a Chromium/Edge executable.');
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'psalm-docs-browser-'));
  const output = path.resolve(option('--output') || fs.mkdtempSync(path.join(os.tmpdir(), 'psalm-docs-evidence-')));
  fs.mkdirSync(output, { recursive: true });
  const server = createServer();
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}/docs/`;
  const processHandle = spawn(browser, [
    '--headless=new', '--no-first-run', '--no-default-browser-check',
    '--disable-gpu', '--disable-extensions', '--remote-debugging-port=0',
    `--user-data-dir=${profile}`, 'about:blank',
  ], { stdio: 'ignore' });
  let connection;
  let browserConnection;
  let spawnError;
  processHandle.once('error', error => { spawnError = error; });
  try {
    const portFile = path.join(profile, 'DevToolsActivePort');
    for (let i = 0; !fs.existsSync(portFile); i++) {
      if (spawnError) throw spawnError;
      assert(i < 200 && processHandle.exitCode === null, 'Browser did not expose DevTools within 20 seconds.');
      await delay(100);
    }
    const [port, endpoint] = fs.readFileSync(portFile, 'utf8').trim().split(/\r?\n/);
    browserConnection = new DevTools(`ws://127.0.0.1:${port}${endpoint}`);
    const target = await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' }).then(r => r.json());
    connection = new DevTools(target.webSocketDebuggerUrl);
    await connection.send('Page.enable');
    await connection.send('Runtime.enable');
    const browserErrors = [];
    connection.socket.addEventListener('message', event => {
      const message = JSON.parse(event.data);
      if (message.method === 'Runtime.exceptionThrown') {
        browserErrors.push(message.params.exceptionDetails.exception?.description || message.params.exceptionDetails.text);
      }
    });
    await connection.send('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1000, deviceScaleFactor: 1, mobile: false });
    await connection.send('Page.navigate', { url });
    await connection.waitFor("document.querySelectorAll('#navigation .nav-link').length > 10 && document.querySelector('#content h1')");
    assert.equal(await connection.evaluate('document.documentElement.lang'), 'ru');
    assert(await connection.evaluate("document.querySelector('#content h1').textContent.length > 0"));
    assert(await connection.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'Desktop horizontal overflow');
    console.log('PASS desktop home, real browser rendering and navigation');

    await connection.evaluate("document.querySelector('#search-open').click(); document.querySelector('#search-input').value='SetSyncVar'; document.querySelector('#search-input').dispatchEvent(new Event('input', {bubbles:true}))");
    await connection.waitFor("document.querySelector('#search-dialog').open && document.querySelectorAll('#search-results a.search-result').length > 0");
    assert(await connection.evaluate("document.querySelector('#search-results').textContent.includes('SetSyncVar')"));
    await connection.evaluate("document.querySelector('#search-results a.search-result').click()");
    await connection.waitFor("location.hash.startsWith('#syncvars') && !document.querySelector('#search-dialog').open");
    console.log('PASS search opens, returns API results and navigates');

    await connection.send('Page.navigate', { url: url + '#net/hook' });
    await connection.waitFor("document.querySelector('#content h1')?.textContent.includes('Net') && document.getElementById('hook')");
    assert(await connection.evaluate("Boolean(document.querySelector('#navigation .nav-link[aria-current]'))"));
    const sourceHref = await connection.evaluate("document.querySelector('#source-link').href");
    assert.match(sourceHref, /\/docs\/source\.html\?file=.*sh_net\.lua/);
    assert(!sourceHref.endsWith('/gamemode/framework/core/sh_net.lua'), 'Source button must open the HTML viewer, not the downloadable Lua URL.');
    await connection.evaluate('window.__copied = null; Object.defineProperty(navigator, "clipboard", {configurable: true, value: {writeText: async text => {window.__copied=text}}}); document.querySelector(".copy-button").click()');
    await connection.waitFor('typeof window.__copied === "string" && window.__copied.length > 0');
    console.log('PASS API deep link and code-copy handler (clipboard API stub)');

    await connection.send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'k', code: 'KeyK', modifiers: 2, windowsVirtualKeyCode: 75 });
    await connection.waitFor("document.querySelector('#search-dialog').open");
    await connection.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'k', code: 'KeyK', modifiers: 2, windowsVirtualKeyCode: 75 });
    await connection.send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27 });
    await connection.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27 });
    await connection.waitFor("!document.querySelector('#search-dialog').open");
    console.log('PASS Ctrl+K and Escape keyboard search');

    await connection.send('Page.navigate', { url: url + '#overview' });
    await connection.waitFor("document.querySelector('#content h1') && !location.hash.includes('/hook')");
    await delay(200);
    const desktop = await connection.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    fs.writeFileSync(path.join(output, 'desktop.png'), Buffer.from(desktop.data, 'base64'));

    await connection.send('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 1, mobile: true });
    await connection.evaluate("document.querySelector('#nav-toggle').click()");
    await connection.waitFor("document.querySelector('#nav-toggle').getAttribute('aria-expanded') === 'true'");
    await connection.evaluate("document.querySelector('#navigation a[href=\"#quickstart\"]').click()");
    await connection.waitFor("location.hash === '#quickstart' && document.querySelector('#nav-toggle').getAttribute('aria-expanded') === 'false'");
    assert(await connection.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'Mobile horizontal overflow');
    await delay(200);
    const mobile = await connection.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    fs.writeFileSync(path.join(output, 'mobile.png'), Buffer.from(mobile.data, 'base64'));
    console.log('PASS 390px mobile navigation, link selection and overflow');

    await connection.send('Page.navigate', { url: sourceHref });
    await connection.waitFor("document.querySelector('#code-view') && !document.querySelector('#code-view').hidden && document.querySelector('#source-code').textContent.length > 0");
    assert.equal(await connection.evaluate("document.querySelector('#file-name').textContent"), 'framework/core/sh_net.lua');
    assert(await connection.evaluate("document.querySelector('#source-code .keyword') !== null"), 'Lua syntax highlighting');
    await connection.evaluate("document.querySelector('#theme-toggle').click()");
    assert.equal(await connection.evaluate('document.documentElement.dataset.theme'), 'light');
    assert(await connection.evaluate("document.querySelector('#line-numbers').textContent.split('\\n').length > 1"));
    assert(await connection.evaluate("document.querySelectorAll('#file-tree .tree-file').length > 50"), 'Public gamemode file tree');
    assert.equal(await connection.evaluate("[...document.querySelectorAll('#file-tree .tree-file')].some(file => file.dataset.file.includes('sv_db.lua'))"), false, 'Database credentials must not appear in the public file tree');
    await connection.evaluate("document.querySelector('#file-tree [data-file=\"framework/core/sh_print.lua\"]').click()");
    await connection.waitFor("document.querySelectorAll('#tabs [role=tab]').length === 2 && document.querySelector('#file-name').textContent.endsWith('sh_print.lua')");
    await connection.evaluate("document.querySelector('#tabs [role=tab][data-file=\"framework/core/sh_net.lua\"]').click()");
    await connection.waitFor("document.querySelector('#file-name').textContent.endsWith('sh_net.lua')");
    await connection.evaluate("document.querySelector('#tabs [data-close=\"framework/core/sh_print.lua\"]').click()");
    assert.equal(await connection.evaluate("document.querySelectorAll('#tabs [role=tab]').length"), 1);
    console.log('PASS file explorer, public file filtering, multi-file tabs, Lua highlighting and theme toggle');

    await connection.send('Page.navigate', { url: 'file:///' + path.join(__dirname, 'index.html').replace(/\\/g, '/') + '#net' });
    await connection.waitFor("document.querySelector('#content h1')?.textContent.includes('Net')");
    console.log('PASS file:// API page without a web server');
    assert.deepEqual(browserErrors, [], 'Uncaught browser JavaScript exceptions');
    console.log(`Screenshots: ${output}`);
  } finally {
    if (connection) connection.close();
    if (processHandle.exitCode === null) processHandle.kill();
    if (browserConnection) browserConnection.close();
    await new Promise(resolve => server.close(resolve));
    // Only the isolated OS temp profile created above is removed.
    for (let i = 0; i < 10; i++) {
      try { fs.rmSync(profile, { recursive: true, force: true }); break; }
      catch { await delay(200); }
    }
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });