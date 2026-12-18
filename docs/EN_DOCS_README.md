# Psalm · documentation

Static reference site for the framework. No build, CDN, npm, or `fetch`.

## Open

- Double-click `index.html` — works over `file://`.
- Or from the checkout root: `node docs/server.cjs` → `http://localhost:8000/docs/`.

The server only serves site files and public Lua sources via an API. The `gamemode/` directory is not exposed directly; `config/`, tests, and private directories are excluded.

## Features

- `Ctrl+K` / `/` — search, `↑`/`↓` + `Enter` — navigate, `Escape` — close.
- Page URLs: `#net`; method URLs: `#net/hook`.
- "Open source ↗" — file viewer with tabs. Works only via `node docs/server.cjs`.
- Responsive dark theme, mobile menu, clipboard copy via Clipboard API with fallback.

## Tests

```sh
node --test docs/site.spec.cjs
```

Browser check (requires Edge or Chromium):

```powershell
node docs/browser.spec.cjs --browser 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
```

Or set `PSALM_BROWSER`.

## Important

When updating the API, read the implementation in `gamemode/framework/` first, then edit `data.js`. Never document methods or guarantees that do not exist in the code.
