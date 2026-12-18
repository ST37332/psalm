'use strict';
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const repo = path.resolve(__dirname, '..');
const gamemode = path.join(repo, 'gamemode');
const assets = new Set(['index.html', 'styles.css', 'data.js', 'app.js', 'favicon.svg', 'source.html', 'source.css', 'source.js']);
function isPublicSource(file) {
  return typeof file === 'string' && /^(?:[a-zA-Z0-9_-]+\/)*[a-zA-Z0-9_.-]+\.lua$/.test(file)
    && !file.split('/').some(part => part.startsWith('.') || /^(?:tests?|private|secrets?)$/i.test(part))
    && !/(?:^|\/)config(?:\/|$)/i.test(file)
    && !/(?:\.spec|_test)\.lua$/i.test(file)
    && !/(?:^|\/)(?:sv_db|.*(?:secret|credential|password|token).*|.*\.local)\.lua$/i.test(file);
}
function listSources() {
  const files = [];
  function walk(directory, prefix = '') {
    for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
      if (entry.isSymbolicLink()) continue;
      const relative = prefix + entry.name;
      if (entry.isDirectory()) {
        if (!entry.name.startsWith('.') && !/^(?:tests?|private|secrets?)$/i.test(entry.name)) walk(path.join(directory, entry.name), relative + '/');
      } else if (entry.isFile() && isPublicSource(relative)) files.push(relative);
    }
  }
  walk(gamemode);
  return files.sort();
}
function createServer() {
  return http.createServer((req, res) => {
    const reply = (status, content, type = 'text/plain') => {
      res.writeHead(status, { 'Content-Type': type + '; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
      res.end(content);
    };
    if (req.method !== 'GET') { reply(405, 'Method not allowed'); return; }
    try {
      const url = new URL(req.url, 'http://localhost');
      if (url.pathname === '/api/files') { reply(200, JSON.stringify(listSources()), 'application/json'); return; }
      if (url.pathname === '/api/source') {
        const file = url.searchParams.get('file');
        if (!isPublicSource(file) || !listSources().includes(file)) { reply(403, 'Source is not public'); return; }
        const filename = path.join(gamemode, ...file.split('/'));
        const real = fs.realpathSync(filename);
        if (!real.startsWith(fs.realpathSync(gamemode) + path.sep)) { reply(403, 'Forbidden'); return; }
        reply(200, fs.readFileSync(real, 'utf8')); return;
      }
      if (url.pathname === '/') { res.writeHead(302, { Location: '/docs/' }); res.end(); return; }
      const asset = url.pathname === '/docs/' ? 'index.html' : url.pathname.replace(/^\/docs\//, '');
      if (!url.pathname.startsWith('/docs/') || !assets.has(asset)) { reply(404, 'Not found'); return; }
      const types = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript', '.svg': 'image/svg+xml' };
      reply(200, fs.readFileSync(path.join(__dirname, asset)), types[path.extname(asset)]);
    } catch { reply(500, 'Unable to read the requested resource'); }
  });
}
module.exports = { createServer, isPublicSource, listSources };
if (require.main === module) {
  const port = Number(process.argv[2] || 8000);
  const server = createServer();
  server.on('error', error => { console.error(error.message); process.exitCode = 1; });
  server.listen(port, '127.0.0.1', () => console.log(`Psalm docs: http://localhost:${server.address().port}/docs/`));
}