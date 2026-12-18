# Psalm · 문서

프레임워크 정적 레퍼런스 사이트. 빌드, CDN, npm, `fetch` 불필요.

## 열기

- `index.html`을 더블클릭 — `file://`에서 동작합니다.
- 또는 checkout 루트에서: `node docs/server.cjs` → `http://localhost:8000/docs/`.

서버는 사이트 파일과 공개 Lua 소스만 API로 제공합니다. `gamemode/` 디렉터리는 직접 노출되지 않으며 `config/`, 테스트, 비공개 디렉터리는 제외됩니다.

## 기능

- `Ctrl+K` / `/` — 검색, `↑`/`↓` + `Enter` — 이동, `Escape` — 닫기.
- 페이지 URL: `#net`, 메서드 URL: `#net/hook`.
- 「소스 열기 ↗」— 탭이 있는 파일 뷰어. `node docs/server.cjs`를 통해서만 동작합니다.
- 반응형 다크 테마, 모바일 메뉴, Clipboard API 및 폴백을 통한 복사.

## 테스트

```sh
node --test docs/site.spec.cjs
```

브라우저 검사 (Edge 또는 Chromium 필요):

```powershell
node docs/browser.spec.cjs --browser 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
```

또는 `PSALM_BROWSER` 설정.

## 중요

API를 업데이트할 때는 먼저 `gamemode/framework/`의 구현을 읽고, 그다음 `data.js`를 수정하세요. 코드에 존재하지 않는 메서드나 보장을 문서화하지 마세요.
