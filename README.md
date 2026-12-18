[中文](./README.cn.md) | **English** | [日本語](./README.jp.md) | [한국어](./README.kr.md) | [Русский](./README.ru.md)

# Psalm

A Garry's Mod gamemode framework written in Lua. Base gamemode — `sandbox`.

## Installation

1. Clone the repository into `garrysmod/gamemodes/psalm/`.
2. Configure `gamemode/schema/config/`. `sv_db.lua` contains a MySQL example: fill in credentials and pick an adapter, or use `sqlite`. Never commit real passwords.
3. Start the server: `+gamemode psalm +map gm_construct`.

> Install the new version as a whole, not over the old one — leftover Lua files may still be loaded by the engine.

## Structure

```text
gamemode/
  init.lua, cl_init.lua, shared.lua   Entry points
  framework/
    bootstrap/                       Loader and explicit manifest
    core/                            Colors, JSON, networking, logging, classes
    runtime/                         Module and addon managers
    libraries/                       Jobs, inventory, permissions, database, utils
    meta/                            Metatable extensions
    modules/                         animation, chat, option, player, sync, tree
    ui/                              VGUI controls, fonts, menus
    vendor/                          database, fonts, render, serialization, text
    hooks/                           Engine hook bindings
  schema/
    config/                          Settings, jobs, skills, database credentials
    addons/                          Game addons: base and squad
docs/                                Static documentation site
```

- Server settings live in `schema/`, not in the core.
- Public `Psalm.*` names and `DATA` paths (e.g. `psalm/chatbox.json`) are unchanged.
- Core load order is defined in `framework/bootstrap/sh_manifest.lua`, module order in each `module.lua`. Dependencies are declared via `deps`.

## Documentation

Open `docs/index.html` or start a local server:

```powershell
python -m http.server 8080 --bind 127.0.0.1
```

URL: **http://127.0.0.1:8080/docs/**. The site is static, with no npm dependencies or CDN.

## Tests

`*.spec.lua` files live next to the subsystems they cover and are excluded from the runtime loader. Requires Lua 5.1, Python 3 and Node.js:

```powershell
& "$repo\gamemode\framework\bootstrap\verify.ps1" `
  -Lua    'C:\Program Files (x86)\Lua\5.1\lua.exe' `
  -Python 'C:\Python314\python.exe' `
  -Node   'C:\Program Files\nodejs\node.exe'
```

Tests use mocks of the Garry's Mod API and do not replace an actual in-game run. Before deploying, manually verify inventory, model and job changes, chat, HUD and resolution changes.

## Migrating from the old layout

If you are upgrading from a previous version, update your own `include` calls and `Psalm.Loader:Include` to the new paths:

| Old | New |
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