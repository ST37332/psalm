# Psalm · ドキュメント

フレームワークの静的リファレンスサイト。ビルド、CDN、npm、`fetch` は不要です。

## 開く

- `index.html` をダブルクリック — `file://` で動作します。
- または checkout ルートから: `node docs/server.cjs` → `http://localhost:8000/docs/`。

サーバーはサイトファイルと公開 Lua ソースのみを API 経由で配信します。`gamemode/` ディレクトリは直接公開されず、`config/`、テスト、プライベートディレクトリは除外されます。

## 機能

- `Ctrl+K` / `/` — 検索、`↑`/`↓` + `Enter` — 移動、`Escape` — 閉じる。
- ページ URL: `#net`、メソッド URL: `#net/hook`。
- 「ソースを開く ↗」— タブ付きファイルビューア。`node docs/server.cjs` 経由でのみ動作。
- レスポンシブなダークテーマ、モバイルメニュー、Clipboard API とフォールバックによるコピー。

## テスト

```sh
node --test docs/site.spec.cjs
```

ブラウザチェック (Edge または Chromium が必要):

```powershell
node docs/browser.spec.cjs --browser 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
```

または `PSALM_BROWSER` を設定。

## 重要

API を更新する際は、まず `gamemode/framework/` の実装を読み、次に `data.js` を編集してください。コードに存在しないメソッドや保証を記載しないでください。
