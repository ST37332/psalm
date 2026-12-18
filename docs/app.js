(function (root) {
  'use strict';
  const realmLabels = { shared: 'SH', server: 'SV', client: 'CL' };
  const escapeHTML = (value) => String(value ?? '').replace(/[&<>"']/g, char => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char]);
  const plainText = value => String(value ?? '').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();
  const normalize = value => plainText(value).toLocaleLowerCase('ru').replace(/ё/g, 'е').trim();
  const badge = realm => realmLabels[realm] ? `<span class="badge ${realm}" title="${{ shared: 'Сервер и клиент', server: 'Только сервер', client: 'Только клиент' }[realm]}">${realmLabels[realm]}</span>` : '';
  function parseRoute(hash) {
    let value;
    try { value = decodeURIComponent(String(hash || '').replace(/^#\/?/, '')); } catch { return { pageId: 'not-found', anchor: '' }; }
    const [pageId, anchor = ''] = value.split('/');
    return { pageId: pageId || 'overview', anchor };
  }
  function buildIndex(pages) {
    const entries = [];
    for (const page of pages) {
      entries.push({ title: page.title, description: page.description, context: page.group, realm: page.realm, href: `#${page.id}`, pageId: page.id });
      for (const section of page.sections) {
        const prose = section.blocks.map(block => block.html || block.description || '').join(' ');
        entries.push({ title: section.title, description: plainText(prose).slice(0, 210), context: page.title, href: `#${page.id}/${section.id}`, pageId: page.id });
        for (const block of section.blocks) if (block.type === 'method') {
          entries.push({ title: block.signature, description: plainText(block.description), context: page.title, realm: block.realm, href: `#${page.id}/${block.id}`, pageId: page.id });
        }
      }
    }
    return entries.map((entry, order) => ({ ...entry, order, searchTitle: normalize(entry.title), searchBody: normalize(`${entry.context} ${entry.description}`) }));
  }
  function search(index, query, limit = 30) {
    const normalized = normalize(query);
    if (!normalized) return index.filter(entry => !entry.href.includes('/')).slice(0, 8);
    const tokens = normalized.split(/\s+/);
    return index.map(entry => {
      if (!tokens.every(token => entry.searchTitle.includes(token) || entry.searchBody.includes(token))) return null;
      let score = entry.searchTitle === normalized ? 1000 : entry.searchTitle.startsWith(normalized) ? 500 : entry.searchTitle.includes(normalized) ? 250 : 0;
      for (const token of tokens) score += entry.searchTitle.includes(token) ? 30 : 1;
      if (!entry.href.includes('/')) score += 4;
      return { entry, score };
    }).filter(Boolean).sort((a, b) => b.score - a.score || a.entry.order - b.entry.order).slice(0, limit).map(result => result.entry);
  }
  function highlightCode(value) {
    const token = /(--[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b(?:local|function|end|if|then|else|elseif|return|true|false|nil|or|and|not|for|do|in)\b|\b\d+(?:\.\d+)?\b)/g;
    let result = '', last = 0;
    for (const match of value.matchAll(token)) {
      result += escapeHTML(value.slice(last, match.index));
      const type = match[0].startsWith('--') ? 'comment' : /^["']/.test(match[0]) ? 'string' : /^\d/.test(match[0]) ? 'number' : 'keyword';
      result += `<span class="token-${type}">${escapeHTML(match[0])}</span>`;
      last = match.index + match[0].length;
    }
    return result + escapeHTML(value.slice(last));
  }
  function renderBlock(block, pageId) {
    switch (block.type) {
      case 'prose': return `<div class="prose">${block.html}</div>`;
      case 'note': return `<aside class="callout${block.warning ? ' warning' : ''}"><strong>${escapeHTML(block.title)}</strong>${block.html}</aside>`;
      case 'code': return `<div class="code-block"><div class="code-header"><span>${escapeHTML(block.label)}</span><button type="button" class="copy-button" aria-label="Скопировать код: ${escapeHTML(block.label)}">Копировать ⧉</button></div><pre><code>${highlightCode(block.value)}</code></pre></div>`;
      case 'table': return `<div class="table-wrap"><table><thead><tr>${block.heads.map(head => `<th scope="col">${escapeHTML(head)}</th>`).join('')}</tr></thead><tbody>${block.rows.map(row => `<tr>${row.map(cell => `<td>${escapeHTML(cell)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
      case 'cards': return `<div class="cards">${block.items.map(item => `<a class="card" href="#${item.page}"><div class="card-top"><span class="card-symbol" aria-hidden="true">${escapeHTML(item.symbol)}</span><span class="card-arrow" aria-hidden="true">↗</span></div><h3>${escapeHTML(item.title)}</h3><p>${escapeHTML(item.text)}</p></a>`).join('')}</div>`;
      case 'method': return `<article class="method" id="${escapeHTML(block.id)}"><header class="method-header"><a href="#${pageId}/${block.id}">${escapeHTML(block.signature)}</a>${badge(block.realm)}</header><div class="method-body"><p>${block.description}</p>${block.returns ? `<div class="returns">Возвращает: ${escapeHTML(block.returns)}</div>` : ''}</div></article>`;
      default: return '';
    }
  }
  function renderPage(page, pages) {
    const home = page.id === 'overview';
    const index = pages.indexOf(page);
    return `<div class="breadcrumbs"><a href="#overview">Документация</a><span aria-hidden="true">/</span><span>${escapeHTML(page.group)}</span>${!home ? `<span aria-hidden="true">/</span><span>${escapeHTML(page.title)}</span>` : ''}</div>
      <header class="${home ? 'hero' : 'page-header'}"><div class="eyebrow">${home ? 'THE PSALM FRAMEWORK' : escapeHTML(page.group.toLocaleUpperCase('ru'))}</div>
      <h1>${home ? 'Основа вашей игры.<br><span>Пространство для идей.</span>' : escapeHTML(page.title)}</h1>
      <p class="lead">${escapeHTML(page.description)}</p>${page.realm ? badge(page.realm) : ''}
      ${home ? '<div class="hero-actions"><a class="button-primary" href="#quickstart">Начать разработку <span aria-hidden="true">→</span></a><a class="button-secondary" href="#net">Открыть API <span aria-hidden="true">↗</span></a></div><div class="hero-meta"><span>Garry’s Mod</span><span>GLua</span><span>Открытый исходный код</span></div>' : ''}</header>
      ${page.sections.map(section => `<section class="section" id="${section.id}"><h2>${escapeHTML(section.title)}<a class="anchor" href="#${page.id}/${section.id}" aria-label="Ссылка на раздел ${escapeHTML(section.title)}">#</a></h2>${section.blocks.map(block => renderBlock(block, page.id)).join('')}</section>`).join('')}
      <p class="source-note">Проверено по исходнику: <a href="source.html?file=${encodeURIComponent(`../gamemode/${page.source}`)}" target="_blank" rel="noopener">${escapeHTML(`gamemode/${page.source}`)} ↗</a></p>
      <nav class="page-bottom" aria-label="Соседние страницы">${index > 0 ? `<a href="#${pages[index - 1].id}"><span>← Предыдущая</span>${escapeHTML(pages[index - 1].title)}</a>` : '<div></div>'}${index < pages.length - 1 ? `<a href="#${pages[index + 1].id}"><span>Следующая →</span>${escapeHTML(pages[index + 1].title)}</a>` : ''}</nav>
      <footer class="site-footer"><span>Psalm / Документация разработчика</span><span>GLua · Без лишних зависимостей</span></footer>`;
  }
  const api = { escapeHTML, plainText, normalize, parseRoute, buildIndex, search, highlightCode, renderBlock, renderPage };
  root.PsalmDocs = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (!root.document) return;
  const document = root.document;
  const pages = root.PSALM_DOCS.pages;
  const index = buildIndex(pages);
  const $ = selector => document.querySelector(selector);
  const navigation = $('#navigation');
  const groups = [...new Set(pages.map(page => page.group))];
  navigation.innerHTML = groups.map(group => `<div class="nav-group"><h2 class="nav-heading">${escapeHTML(group.toLocaleUpperCase('ru'))}</h2>${pages.filter(page => page.group === group).map(page => `<a class="nav-link" href="#${page.id}"><span class="nav-icon" aria-hidden="true">${escapeHTML(page.icon)}</span>${escapeHTML(page.title)}${badge(page.realm)}</a>`).join('')}</div>`).join('');
  function setNav(open) {
    document.body.classList.toggle('nav-open', open);
    $('#sidebar').inert = root.matchMedia('(max-width: 760px)').matches && !open;
    $('#nav-toggle').setAttribute('aria-expanded', String(open));
    $('#nav-toggle').setAttribute('aria-label', open ? 'Закрыть навигацию' : 'Открыть навигацию');
    $('#nav-backdrop').hidden = !open;
  }
  function renderRoute(focus = false) {
    const route = parseRoute(root.location.hash);
    const page = pages.find(page => page.id === route.pageId);
    setNav(false);
    if (!page) {
      $('#content').innerHTML = '<div class="empty-state"><div class="eyebrow">404 · ДОКУМЕНТАЦИЯ</div><h1>Страница не найдена</h1><p>Проверьте адрес или найдите нужный API через поиск.</p><a class="button-primary" href="#overview">К введению →</a></div>';
      $('#outline').innerHTML = '';
      $('#source-link').hidden = true;
      document.title = 'Страница не найдена — Psalm';
    } else {
      $('#content').innerHTML = renderPage(page, pages);
      $('#outline').innerHTML = page.sections.map(section => `<a href="#${page.id}/${section.id}">${escapeHTML(section.title)}</a>`).join('');
      $('#source-link').href = `source.html?file=${encodeURIComponent(`../gamemode/${page.source}`)}`;
      $('#source-link').target = '_blank';
      $('#source-link').rel = 'noopener';
      $('#source-link').hidden = false;
      document.title = `${page.title} — Psalm`;
    }
    for (const link of navigation.querySelectorAll('a')) {
      if (link.hash === `#${route.pageId}`) link.setAttribute('aria-current', 'page');
      else link.removeAttribute('aria-current');
    }
    root.requestAnimationFrame(() => {
      const target = route.anchor && document.getElementById(route.anchor);
      if (target && $('#content').contains(target)) {
        target.scrollIntoView({ block: 'start', behavior: 'instant' });
        if (focus) { target.setAttribute('tabindex', '-1'); target.focus({ preventScroll: true }); }
      } else {
        root.scrollTo({ top: 0, behavior: 'instant' });
        if (focus) $('#main').focus({ preventScroll: true });
      }
    });
  }
  root.addEventListener('hashchange', () => renderRoute(true));
  $('#nav-toggle').addEventListener('click', () => {
    const open = !document.body.classList.contains('nav-open');
    setNav(open);
    if (open) (navigation.querySelector('[aria-current]') || navigation.querySelector('a')).focus();
  });
  $('#nav-backdrop').addEventListener('click', () => { setNav(false); $('#nav-toggle').focus(); });
  navigation.addEventListener('click', event => { if (event.target.closest('a')) setNav(false); });
  document.querySelector('.skip-link').addEventListener('click', event => { event.preventDefault(); $('#main').focus(); });
  const dialog = $('#search-dialog');
  const input = $('#search-input');
  let results = [], active = 0, previousFocus;
  function selectResult(next, focus = false) {
    const links = [...$('#search-results').querySelectorAll('a')];
    if (!links.length) return;
    active = (next + links.length) % links.length;
    links.forEach((link, i) => {
      link.classList.toggle('selected', i === active);
      if (i === active) link.setAttribute('aria-current', 'true'); else link.removeAttribute('aria-current');
    });
    if (focus) links[active].focus();
    links[active].scrollIntoView({ block: 'nearest' });
  }
  function updateSearch() {
    results = search(index, input.value);
    active = 0;
    $('#search-results').innerHTML = results.map(result => `<a class="search-result" href="${escapeHTML(result.href)}"><strong>${escapeHTML(result.title)}${badge(result.realm)}</strong><small>${escapeHTML(result.context)} · ${escapeHTML(result.description.slice(0, 145))}</small></a>`).join('');
    $('#search-status').textContent = input.value.trim() ? results.length ? `Найдено: ${results.length}${results.length === 30 ? ' (первые 30)' : ''}` : 'Ничего не найдено. Попробуйте имя API или другое слово.' : 'Быстрый переход · Начните вводить имя API или тему';
    selectResult(0);
  }
  function openSearch() {
    if (dialog.open) { input.focus(); return; }
    previousFocus = document.activeElement;
    setNav(false);
    dialog.showModal();
    updateSearch();
    input.focus();
    input.select();
  }
  function closeSearch() { dialog.close(); }
  $('#search-open').addEventListener('click', openSearch);
  $('#search-close').addEventListener('click', closeSearch);
  dialog.addEventListener('close', () => { if (previousFocus?.isConnected) previousFocus.focus(); });
  dialog.addEventListener('click', event => {
    if (event.target === dialog) {
      const box = dialog.getBoundingClientRect();
      if (event.clientX < box.left || event.clientX > box.right || event.clientY < box.top || event.clientY > box.bottom) closeSearch();
    }
  });
  input.addEventListener('input', updateSearch);
  $('#search-results').addEventListener('click', event => {
    const link = event.target.closest('a');
    if (!link) return;
    closeSearch();
    if (root.location.hash === link.hash) renderRoute(true);
  });
  dialog.addEventListener('keydown', event => {
    if (event.key === 'Escape') {
      event.preventDefault();
      closeSearch();
    } else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault();
      selectResult(active + (event.key === 'ArrowDown' ? 1 : -1), document.activeElement !== input);
    } else if (event.key === 'Enter' && document.activeElement === input && results[active]) {
      event.preventDefault();
      const hash = results[active].href;
      closeSearch();
      if (root.location.hash === hash) renderRoute(true); else root.location.hash = hash;
    }
  });
  document.addEventListener('keydown', event => {
    const typing = event.target.closest('input, textarea, select, [contenteditable="true"]');
    if (((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') || (event.key === '/' && !typing && !event.ctrlKey && !event.metaKey && !event.altKey)) {
      event.preventDefault(); openSearch();
    }
    if (event.key === 'Escape' && document.body.classList.contains('nav-open')) { setNav(false); $('#nav-toggle').focus(); }
    if (event.key === 'Tab' && document.body.classList.contains('nav-open')) {
      const controls = [$('#nav-toggle'), ...navigation.querySelectorAll('a')];
      const first = controls[0], last = controls[controls.length - 1];
      if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
      else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
    }
  });
  root.matchMedia('(max-width: 760px)').addEventListener('change', () => setNav(false));
  async function copyText(text) {
    try { if (root.navigator.clipboard?.writeText) { await root.navigator.clipboard.writeText(text); return true; } } catch { /* file:// may deny clipboard; use selection fallback. */ }
    const textarea = document.createElement('textarea');
    textarea.value = text;
    textarea.setAttribute('readonly', '');
    textarea.style.cssText = 'position:fixed;left:-9999px;top:0';
    document.body.append(textarea);
    const focused = document.activeElement;
    textarea.select();
    let copied = false;
    try { copied = document.execCommand('copy'); } catch { /* Report failure rather than false success. */ }
    textarea.remove();
    if (focused?.isConnected) focused.focus({ preventScroll: true });
    return copied;
  }
  $('#content').addEventListener('click', async event => {
    const button = event.target.closest('.copy-button');
    if (!button) return;
    const code = button.closest('.code-block').querySelector('pre code');
    const copied = await copyText(code.textContent);
    button.textContent = copied ? 'Скопировано ✓' : 'Выделите код вручную';
    $('#announcement').textContent = copied ? 'Код скопирован в буфер обмена.' : 'Буфер обмена недоступен. Выделите и скопируйте код вручную.';
    root.setTimeout(() => { if (button.isConnected) button.textContent = 'Копировать ⧉'; }, 2200);
  });
  renderRoute();
})(typeof window !== 'undefined' ? window : globalThis);