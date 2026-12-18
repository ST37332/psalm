[中文](./README.cn.md) | [English](./README.md) | [日本語](./README.jp.md) | [한국어](./README.kr.md) | **Русский**

# Psalm

Lua-фреймворк игрового режима для Garry's Mod. Базовый режим — `sandbox`.

## Установка

1. Склонируйте репозиторий в `garrysmod/gamemodes/psalm/`.
2. Настройте `gamemode/schema/config/`. В `sv_db.lua` — пример MySQL: укажите реквизиты и выберите адаптер либо `sqlite`. Не публикуйте реальные пароли.
3. Запустите сервер: `+gamemode psalm +map gm_construct`.

> Устанавливайте новую версию целиком, а не поверх старой: остатки старых Lua-файлов могут загружаться движком.

## Структура

```text
gamemode/
  init.lua, cl_init.lua, shared.lua   Точки входа
  framework/
    bootstrap/                       Загрузчик и явный манифест
    core/                            Цвета, JSON, сеть, логирование, классы
    runtime/                         Менеджеры модулей и аддонов
    libraries/                       Профессии, инвентарь, права, БД, утилиты
    meta/                            Расширения метатаблиц
    modules/                         animation, chat, option, player, sync, tree
    ui/                              VGUI-компоненты, шрифты, меню
    vendor/                          database, fonts, render, serialization, text
    hooks/                           Подключения к хукам движка
  schema/
    config/                          Настройки, профессии, навыки, БД
    addons/                          Игровые аддоны base и squad
docs/                                Статический сайт документации
```

- Настройки сервера — в `schema/`, не в ядре.
- Публичные имена `Psalm.*` и пути `DATA` (например `psalm/chatbox.json`) сохранены.
- Порядок загрузки ядра задан в `framework/bootstrap/sh_manifest.lua`, модулей — в их `module.lua`. Зависимости — через `deps`.

## Документация

Откройте `docs/index.html` или запустите локальный сервер:

```powershell
python -m http.server 8080 --bind 127.0.0.1
```

Адрес: **http://127.0.0.1:8080/docs/**. Сайт статический, без npm-зависимостей и CDN.

## Проверки

Проверки `*.spec.lua` лежат рядом с подсистемами и исключены из runtime-загрузки. Требуется Lua 5.1, Python 3 и Node.js:

```powershell
& "$repo\gamemode\framework\bootstrap\verify.ps1" `
  -Lua    'C:\Program Files (x86)\Lua\5.1\lua.exe' `
  -Python 'C:\Python314\python.exe' `
  -Node   'C:\Program Files\nodejs\node.exe'
```

Проверки используют моки API Garry's Mod и не заменяют запуск в GMod. Перед развёртыванием вручную проверьте инвентарь, смену моделей и профессий, чат, HUD и смену разрешения.

## Миграция со старой структуры

Если вы обновляетесь с прежней версии, обновите собственные `include` и `Psalm.Loader:Include` на новые пути:

| Было | Стало |
| --- | --- |
| `gamemode/psalm/boot/` | `gamemode/framework/bootstrap/` |
| `psalm/sh_auto.lua` | `framework/bootstrap/sh_manifest.lua` |
| `psalm/sh_meta.lua` | `framework/core/sh_class.lua` |
| `psalm/engine/base/` | `framework/core/` |
| `psalm/engine/libraries/` | `framework/libraries/` |
| `engine/external/`, `libraries/thirdparty/` | `framework/vendor/` |
| `engine/gui/`, `engine/ui/` | `framework/ui/` |
| `psalm/modules/` | `framework/modules/` |
| `psalm/config/`, `addons/` | `schema/config/`, `schema/addons/` |