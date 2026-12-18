# Psalm · документация

Статический справочник по фреймворку. Без сборки, CDN, npm и `fetch`.

## Открыть

- Дважды щёлкните `index.html` — работает по `file://`.
- Либо из корня checkout: `node docs/server.cjs` → `http://localhost:8000/docs/`.

Сервер отдаёт только файлы сайта и публичные Lua-исходники через API. Каталог `gamemode/` напрямую не раздаётся; исключены `config/`, тесты и приватные каталоги.

## Возможности

- `Ctrl+K` / `/` — поиск, `↑`/`↓` + `Enter` — переход, `Escape` — закрыть.
- Адреса: `#net` (страница), `#net/hook` (метод).
- «Открыть исходный код ↗» — просмотр файлов в редакторе с вкладками. Работает только через `node docs/server.cjs`.
- Адаптивная тёмная тема, мобильное меню, копирование через Clipboard API с fallback.

## Проверки

```sh
node --test docs/site.spec.cjs
```

Браузерная проверка (нужен Edge или Chromium):

```powershell
node docs/browser.spec.cjs --browser 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
```

Или задайте `PSALM_BROWSER`.

## Важно

При обновлении API сначала прочитайте реализацию в `gamemode/framework/`, затем правьте `data.js`. Не документируйте методы и обещания, которых нет в коде.
