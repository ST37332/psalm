# Psalm · 文档

框架的静态参考站点。无需构建、CDN、npm 或 `fetch`。

## 打开

- 双击 `index.html` — 支持 `file://`。
- 或在 checkout 根目录运行：`node docs/server.cjs` → `http://localhost:8000/docs/`。

服务器仅通过 API 提供站点文件和公开的 Lua 源码。`gamemode/` 目录不直接对外，`config/`、测试和私有目录均被排除。

## 功能

- `Ctrl+K` / `/` — 搜索，`↑`/`↓` + `Enter` — 跳转，`Escape` — 关闭。
- 页面地址：`#net`；方法地址：`#net/hook`。
- 「打开源码 ↗」— 带标签页的文件查看器。仅通过 `node docs/server.cjs` 生效。
- 响应式深色主题、移动端菜单、Clipboard API 复制及回退方案。

## 测试

```sh
node --test docs/site.spec.cjs
```

浏览器检查（需要 Edge 或 Chromium）：

```powershell
node docs/browser.spec.cjs --browser 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
```

或设置 `PSALM_BROWSER`。

## 重要

更新 API 时，请先阅读 `gamemode/framework/` 中的实现，再修改 `data.js`。不要记录代码中不存在的方法或承诺。
