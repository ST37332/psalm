**中文** | [English](./README.md) | [日本語](./README.jp.md) | [한국어](./README.kr.md) | [Русский](./README.ru.md)

# Psalm

基于 Lua 的 Garry's Mod 游戏模式框架。基础模式为 `sandbox`。

## 安装

1. 将仓库克隆到 `garrysmod/gamemodes/psalm/`。
2. 配置 `gamemode/schema/config/`。`sv_db.lua` 中包含 MySQL 示例：填写凭据并选择适配器，或改用 `sqlite`。请勿提交真实密码。
3. 启动服务器：`+gamemode psalm +map gm_construct`。

> 请整体替换安装新版本，而非覆盖旧版本——残留的旧 Lua 文件仍可能被引擎加载。

## 目录结构

```text
gamemode/
  init.lua, cl_init.lua, shared.lua  入口文件
  framework/
    bootstrap/                       加载器与显式清单
    core/                            颜色、JSON、网络、日志、类
    runtime/                         模块与插件管理器
    libraries/                       职业、背包、权限、数据库、工具
    meta/                            元表扩展
    modules/                         animation, chat, option, player, sync, tree
    ui/                              VGUI 控件、字体、菜单
    vendor/                          database, fonts, render, serialization, text
    hooks/                           引擎钩子绑定
  schema/
    config/                          设置、职业、技能、数据库凭据
    addons/                          游戏插件：base 与 squad
docs/                                静态文档站点
```

- 服务器设置位于 `schema/`，而非核心代码。
- 公共名称 `Psalm.*` 与 `DATA` 路径（如 `psalm/chatbox.json`）保持不变。
- 核心加载顺序由 `framework/bootstrap/sh_manifest.lua` 定义，模块顺序由各自的 `module.lua` 定义。依赖通过 `deps` 声明。

## 文档

打开 `docs/index.html`，或启动本地服务器：

```powershell
python -m http.server 8080 --bind 127.0.0.1
```

地址：**http://127.0.0.1:8080/docs/**。站点为静态，无需 npm 依赖或 CDN。

## 测试

`*.spec.lua` 文件与对应子系统放在一起，并被运行时加载器排除。需要 Lua 5.1、Python 3 和 Node.js：

```powershell
& "$repo\gamemode\framework\bootstrap\verify.ps1" `
  -Lua    'C:\Program Files (x86)\Lua\5.1\lua.exe' `
  -Python 'C:\Python314\python.exe' `
  -Node   'C:\Program Files\nodejs\node.exe'
```

测试基于 Garry's Mod API 的 mock，不能替代在 GMod 中实际运行。部署前请手动检查背包、模型与职业切换、聊天、HUD 以及分辨率变更。

## 从旧结构迁移

若从旧版本升级，请将你自己的 `include` 与 `Psalm.Loader:Include` 更新为新路径：

| 旧 | 新 |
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
