(function () {
  'use strict';
  const $ = selector => document.querySelector(selector);
  const status = $('#status');
  const code = $('#source-code');
  const lineNumbers = $('#line-numbers');
  const copyButton = $('#copy-source');
  const themeButton = $('#theme-toggle');
  const openFiles = new Map();
  let activeFile = '';
  let allowedFiles = new Set();

  const escapeHTML = value => String(value).replace(/[&<>"']/g, char => (
    { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[char]
  ));
  const luaKeywords = new Set('and break do else elseif end false for function goto if in local nil not or repeat return then true until while'.split(' '));

  function highlightLua(source) {
    const token = /(--\[\[.*?\]\]|--[^\n]*|\[\[.*?\]\]|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b[A-Za-z_][\w]*\b|\b\d+(?:\.\d+)?\b)/gs;
    let result = '', last = 0;
    for (const match of source.matchAll(token)) {
      result += escapeHTML(source.slice(last, match.index));
      const value = match[0];
      let type = 'plain';
      if (value.startsWith('--')) type = 'comment';
      else if (/^["'\[]/.test(value)) type = 'string';
      else if (/^\d/.test(value)) type = 'number';
      else if (luaKeywords.has(value)) type = 'keyword';
      else if (/^[A-Z_][A-Z\d_]*$/.test(value)) type = 'constant';
      result += type === 'plain' ? escapeHTML(value) : `<span class="${type}">${escapeHTML(value)}</span>`;
      last = match.index + value.length;
    }
    return result + escapeHTML(source.slice(last));
  }

  function setTheme(theme) {
    document.documentElement.dataset.theme = theme;
    const light = theme === 'light';
    themeButton.setAttribute('aria-label', light ? 'Включить тёмную тему' : 'Включить светлую тему');
    themeButton.innerHTML = light ? '☾ <span>Тёмная тема</span>' : '☼ <span>Светлая тема</span>';
    try { localStorage.setItem('psalm-docs-theme', theme); } catch { /* Storage may be unavailable. */ }
  }
  themeButton.addEventListener('click', () => {
    setTheme(document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark');
  });
  try {
    const savedTheme = localStorage.getItem('psalm-docs-theme');
    if (savedTheme === 'light' || savedTheme === 'dark') setTheme(savedTheme);
  } catch { /* Keep the default theme when storage is unavailable. */ }

  function fileLabel(file) { return file.split('/').pop(); }

  function showEmpty(message) {
    status.textContent = message;
    status.hidden = false;
    $('#code-view').hidden = true;
    $('#empty-editor').hidden = true;
    copyButton.disabled = true;
  }

  function renderTabs() {
    $('#tabs').innerHTML = [...openFiles.keys()].map(file => `
      <div class="tab${file === activeFile ? ' active' : ''}" role="presentation">
        <button class="tab-select" type="button" role="tab" aria-selected="${file === activeFile}" data-file="${escapeHTML(file)}" title="${escapeHTML(file)}">
          <span class="lua-icon">λ</span>${escapeHTML(fileLabel(file))}
        </button>
        <button class="tab-close" type="button" data-close="${escapeHTML(file)}" aria-label="Закрыть ${escapeHTML(fileLabel(file))}">×</button>
      </div>
    `).join('');
  }

  function activateFile(file) {
    const content = openFiles.get(file);
    if (content === undefined) return;
    activeFile = file;
    renderTabs();
    $('#file-name').textContent = file;
    document.title = `${fileLabel(file)} — Psalm`;
    code.innerHTML = highlightLua(content);
    lineNumbers.textContent = Array.from({ length: content.split('\n').length }, (_, i) => i + 1).join('\n');
    status.hidden = true;
    $('#empty-editor').hidden = true;
    $('#code-view').hidden = false;
    copyButton.disabled = false;
  }

  async function openFile(file) {
    if (!allowedFiles.has(file)) return;
    if (!openFiles.has(file)) {
      status.hidden = false;
      status.textContent = `Загрузка ${file}…`;
      $('#code-view').hidden = true;
      $('#empty-editor').hidden = true;
      try {
        const response = await fetch(`/api/source?file=${encodeURIComponent(file)}`);
        if (!response.ok) throw new Error(
          response.status === 403
            ? 'Этот файл не входит в список доступных исходников.'
            : `Не удалось загрузить файл (HTTP ${response.status}).`
        );
        openFiles.set(file, await response.text());
      } catch (error) {
        showEmpty(`${error.message} Запустите сервер документации командой node docs/server.cjs из корня проекта.`);
        return;
      }
    }
    activateFile(file);
  }

  function makeTree(files) {
    const root = { folders: new Map(), files: [] };
    for (const file of files) {
      const parts = file.split('/');
      let node = root;
      for (const folder of parts.slice(0, -1)) {
        if (!node.folders.has(folder)) node.folders.set(folder, { folders: new Map(), files: [] });
        node = node.folders.get(folder);
      }
      node.files.push(file);
    }

    const render = (node, depth = 0) => {
      const folders = [...node.folders.entries()].sort(([a], [b]) => a.localeCompare(b));
      const fileEntries = [...node.files].sort().map(file => [fileLabel(file), file]);
      return [...folders, ...fileEntries].map(([name, item]) => {
        const pad = `--depth:${depth}`;
        if (typeof item === 'string') {
          return `<button class="tree-file" type="button" data-file="${escapeHTML(item)}" style="${pad}" title="${escapeHTML(item)}"><span class="tree-file-icon">λ</span>${escapeHTML(name)}</button>`;
        }
        return `<details class="tree-folder" open><summary style="${pad}"><span class="folder-chevron">⌄</span>${escapeHTML(name)}</summary>${render(item, depth + 1)}</details>`;
      }).join('');
    };

    $('#file-tree').innerHTML = render(root) || '<p class="tree-empty">Нет доступных Lua-файлов</p>';
  }

  $('#file-tree').addEventListener('click', event => {
    const button = event.target.closest('[data-file]');
    if (button) openFile(button.dataset.file);
  });

  $('#tabs').addEventListener('click', event => {
    const close = event.target.closest('[data-close]');
    if (close) {
      const file = close.dataset.close;
      const tabs = [...openFiles.keys()];
      const index = tabs.indexOf(file);
      openFiles.delete(file);
      if (activeFile === file) {
        const next = [...openFiles.keys()][Math.min(index, openFiles.size - 1)];
        activeFile = next || '';
        if (next) activateFile(next);
        else {
          renderTabs();
          $('#file-name').textContent = '';
          document.title = 'Исходный код — Psalm';
          showEmpty('Откройте файл из дерева слева');
          status.hidden = true;
          $('#empty-editor').hidden = false;
        }
      } else {
        renderTabs();
      }
      return;
    }
    const tab = event.target.closest('[data-file]');
    if (tab) activateFile(tab.dataset.file);
  });

  copyButton.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(openFiles.get(activeFile) || '');
      copyButton.textContent = 'Скопировано ✓';
    } catch {
      copyButton.textContent = 'Буфер недоступен';
    }
    setTimeout(() => { copyButton.textContent = 'Копировать'; }, 1800);
  });

  async function init() {
    try {
      const response = await fetch('/api/files');
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const files = await response.json();
      if (!Array.isArray(files)) throw new Error('Некорректный список файлов');
      allowedFiles = new Set(files);
      makeTree(files);

      const requested = new URLSearchParams(location.search).get('file');
      let initial = '';
      if (requested) {
        try {
          const url = new URL(requested, location.href);
          const prefix = new URL('../gamemode/', location.href).pathname;
          if (url.origin === location.origin && url.pathname.startsWith(prefix)) {
            initial = decodeURIComponent(url.pathname.slice(prefix.length));
          }
        } catch { /* Ignore malformed file links and show the workspace. */ }
      }

      if (initial && allowedFiles.has(initial)) {
        await openFile(initial);
      } else {
        status.hidden = true;
        $('#empty-editor').hidden = false;
        document.title = 'Исходный код — Psalm';
      }
    } catch (error) {
      makeTree([]);
      showEmpty(`Не удалось подключиться к серверу исходников (${error.message}). Запустите команду node docs/server.cjs из корня проекта.`);
    }
  }

  init();
})();