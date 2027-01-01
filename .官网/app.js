'use strict'
;(() => {
  const $ = (q) => document.querySelector(q)
  const $$ = (q) => Array.from(document.querySelectorAll(q))
  const root = document.documentElement
  const { kind, repo, source, ui, articles, projects, software, features, links, translations } =
    window.site
  const system = matchMedia('(prefers-color-scheme:dark)')
  const languages = {
    zh: '🇨🇳 简体中文',
    zhHant: '🇨🇳 繁體中文',
    bo: '🇨🇳 བོད་ཡིག',
    en: '🇺🇸 English',
    ja: '🇯🇵 日本語',
    fr: '🇫🇷 Français',
    es: '🇪🇸 Español',
    de: '🇩🇪 Deutsch',
    ru: '🇷🇺 Русский',
    ko: '🇰🇷 한국어',
  }
  const icons = {
    theme: 'M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20 M12 2v20 M15 5v14 M18 7v10',
    language: 'M2 5h12M8 2v3M4 8q3 6 8 7M12 5Q10 13 3 16M12 21l5-13 5 13M14 17h6',
    menu: 'M6 9l6 6 6-6',
    out: 'M6 18L18 6M7 6h11v11',
    down: 'M12 4v16m-7-7 7 7 7-7',
    up: 'M12 20V4m-7 7 7-7 7 7',
    next: 'M5 12h14m-6-6 6 6-6 6',
    prev: 'M19 12H5m6 6-6-6 6-6',
    search: 'M10 3a7 7 0 1 0 0 14 7 7 0 1 0 0-14M15 15l6 6',
  }
  const icon = (name) => '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="' + icons[name] + '"/></svg>'
  const esc = (x) =>
    String(x)
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
  function anchor(url, html, css = '') {
    if (/^GitHub(?:\s|<|$)/.test(html)) css = (css + ' github-mark').trim()
    const attrs = url.startsWith('#') ? '' : ' target="_blank" rel="noopener noreferrer"'
    return '<a href="' + esc(url) + '" class="' + css + '"' + attrs + '>' + html + '</a>'
  }
  const pref = (name) => 'JobsKits.site.' + name
  const stored = (name) => {
    try {
      return localStorage.getItem(pref(name))
    } catch {
      return null
    }
  }
  const themeModes = ['system', 'light', 'dark']
  const valid = (key, value) =>
    (key === 'theme' ? themeModes : ['system', ...Object.keys(languages)]).includes(value)
      ? value
      : 'system'
  const prefs = { theme: valid('theme', stored('theme')), language: valid('language', stored('language')) }
  function language() {
    if (prefs.language !== 'system') return prefs.language
    for (const locale of navigator.languages || [navigator.language]) {
      if (/^zh(-|$)/i.test(locale)) return /Hant|TW|HK|MO/i.test(locale) ? 'zhHant' : 'zh'
      const base = locale.toLowerCase().split('-')[0]
      if (languages[base]) return base
    }
    return 'en'
  }
  let lang,
    t,
    page,
    active = 0,
    scene,
    items = [],
    controls = [],
    currentMenu
  let params = new URLSearchParams(location.search)
  let query = params.get('q') || '',
    category = params.get('group') || 'all'
  const number = (n) => new Intl.NumberFormat(root.lang, { minimumIntegerDigits: 2 }).format(n)
  const words = (k) => t[k] || k
  const catalog = software ? 'software' : articles ? 'articles' : projects ? 'projects' : ''
  function appearance() {
    root.dataset.mode = prefs.theme === 'system' ? (system.matches ? 'dark' : 'light') : prefs.theme
  }
  function buttons() {
    for (const key of ['theme', 'language']) {
      const el = $('#' + key)
      const label = key === 'theme' ? t[prefs.theme] : languages[prefs.language] || t.system
      el.title = t[key] + ' · ' + label
      el.setAttribute('aria-label', el.title)
      el.innerHTML = icon(key) + '<span>' + t[key] + '</span>' + icon('menu')
    }
  }
  const menu = $('.options')
  function close(restore = false) {
    if (!currentMenu) return
    const button = currentMenu
    currentMenu = null
    button.setAttribute('aria-expanded', 'false')
    menu.classList.remove('show')
    menu.inert = true
    setTimeout(() => {
      if (!currentMenu) menu.hidden = true
    }, 180)
    if (restore) button.focus()
  }
  function place() {
    if (!currentMenu) return
    const b = currentMenu.getBoundingClientRect()
    menu.style.top = b.bottom + 'px'
    menu.style.left = Math.max(6, b.right - menu.offsetWidth) + 'px'
    menu.style.maxHeight = 'min(65vh,' + (innerHeight - b.bottom - 12) + 'px)'
  }
  function choose(button) {
    const key = button.id
    if (currentMenu === button) return close(true)
    close()
    currentMenu = button
    button.setAttribute('aria-expanded', 'true')
    menu.inert = false
    menu.hidden = false
    const opts = key === 'theme' ? themeModes : ['system', ...Object.keys(languages)]
    menu.innerHTML = opts
      .map(
        (v) =>
          '<button data-value="' +
          v +
          '" aria-pressed="' +
          (prefs[key] === v) +
          '">' +
          (languages[v] || t[v]) +
          '</button>',
      )
      .join('')
    place()
    menu.classList.add('show')
    menu.querySelector('[aria-pressed=true]').focus({ preventScroll: true })
  }
  $('.preferences').onclick = (e) => {
    const b = e.target.closest('button')
    if (b) choose(b)
  }
  menu.onclick = (e) => {
    const b = e.target.closest('button')
    if (!b || !currentMenu) return
    const key = currentMenu.id
    prefs[key] = valid(key, b.dataset.value)
    try {
      localStorage.setItem(pref(key), prefs[key])
    } catch {}
    close(true)
    if (key === 'language') render()
    else {
      appearance()
      buttons()
    }
  }
  document.addEventListener('pointerdown', (e) => {
    if (!e.target.closest('.options,.preferences')) close()
  })
  document.addEventListener('focusin', (e) => {
    if (!e.target.closest('.options,.preferences')) close()
  })
  document.addEventListener('keydown', (e) => {
    if (!currentMenu) return
    if (e.key === 'Escape') {
      close(true)
      return
    }
    const options = Array.from(menu.children)
    const i = options.indexOf(document.activeElement)
    const dest = {
      ArrowDown: (i + 1) % options.length,
      ArrowUp: (i - 1 + options.length) % options.length,
      Home: 0,
      End: options.length - 1,
    }[e.key]
    if (dest !== undefined) {
      e.preventDefault()
      options[dest].focus()
    }
  })
  function select(i) {
    active = (i + controls.length) % controls.length
    const row = controls[active]
    $('.switch a').textContent = number(active + 1) + ' / ' + row.name + ' ↗'
    $('.switch a').href = row.url
    scene?.(active)
  }
  const canvas = $('canvas')
  canvas.onkeydown = (e) => {
    if (e.key === 'ArrowLeft' || e.key === 'ArrowRight') {
      e.preventDefault()
      select(active + (e.key === 'ArrowLeft' ? -1 : 1))
    }
    if (e.key === 'Enter') $('.switch a').click()
  }
  $('#prev').onclick = () => select(active - 1)
  $('#next').onclick = () => select(active + 1)
  function jumpState() {
    const y = scrollY,
      h = document.documentElement.scrollHeight - innerHeight
    $('.jump').hidden = h <= 2
    $('#top').disabled = y <= 1
    $('#bottom').disabled = y >= h - 1
    let group
    for (const section of $$('section'))
      if (section.getBoundingClientRect().top <= $('header').offsetHeight + 4) group = section.id
    if (y >= h - 1) group = 'storage'
    for (const a of $$('nav a')) {
      if (a.hash === '#' + group) a.setAttribute('aria-current', 'location')
      else a.removeAttribute('aria-current')
    }
  }
  $('#top').onclick = () => scrollTo(0, 0)
  $('#bottom').onclick = () => scrollTo(0, root.scrollHeight)
  window.addEventListener('scroll', jumpState, { passive: true })
  new ResizeObserver(() => {
    root.style.setProperty('--head', $('header').offsetHeight + 'px')
    place()
    jumpState()
  }).observe($('header'))
  function withCode(text) {
    return esc(text).replace(
      /`([^`]+)`/g,
      (_, cmd) =>
        '<code>' +
        cmd +
        '</code>' +
        (cmd.includes(' ') ? '<button class="copy">' + t.copy + '</button>' : ''),
    )
  }
  $('#sections').addEventListener('click', async (e) => {
    const b = e.target.closest('.copy')
    if (!b) return
    try {
      await navigator.clipboard.writeText(b.previousElementSibling.textContent)
      b.textContent = t.copied
    } catch {
      const r = document.createRange()
      r.selectNodeContents(b.previousElementSibling)
      getSelection().removeAllRanges()
      getSelection().addRange(r)
      b.textContent = t.copyFail
    }
    setTimeout(() => (b.textContent = t.copy), 1800)
  })
  function softwareCard(item, i) {
    const guide = lang === 'zh' ? item.zh : item.en
    const detail = (key) =>
      '<h4>' +
      t[key] +
      '</h4><ol>' +
      guide[key].map((s) => '<li>' + withCode(s) + '</li>').join('') +
      '</ol>'
    const alt = item.local[lang]
    return (
      '<article class="tool" id="tool-' +
      i +
      '"><div class="num">' +
      number(i + 1) +
      ' / ' +
      words(item.group) +
      '</div><h3>' +
      esc(guide.name) +
      '</h3><p>' +
      withCode(alt || guide.description) +
      '</p><div class="links">' +
      anchor(guide.url, 'GitHub ↗') +
      (guide.docs ? anchor(guide.docs, t.docs + ' ↗') : '') +
      '</div><details><summary>' +
      t.guide +
      (alt ? ' · English' : '') +
      '</summary><div lang="' +
      (lang === 'zh' ? 'zh' : 'en') +
      '">' +
      detail('install') +
      detail('usage') +
      '<aside>' +
      withCode(guide.note) +
      '</aside></div></details></article>'
    )
  }
  function projectCard(item, i) {
    const [name, desc] = item.labels[lang]
    return (
      '<article class="tile"><div class="num">' +
      number(i + 1) +
      ' / ' +
      words(item.group) +
      '</div>' +
      anchor(
        item.url,
        '<h3>' +
          esc(name) +
          icon('out') +
          '</h3><p>' +
          esc(desc) +
          '</p><span class="small">' +
          item.name +
          '</span>',
      ) +
      '<div class="links">' +
      anchor(item.git, 'GitHub ↗') +
      '</div></article>'
    )
  }
  function catalogHtml() {
    items = articles || projects || software
    const groups = ['all', ...new Set(items.map((i) => i.group))]
    if (!groups.includes(category)) category = 'all'
    const cards = items.map((item, i) => {
      if (software) return softwareCard(item, i)
      if (projects) return projectCard(item, i)
      return anchor(
        item.url,
        '<span class="num">' + number(i + 1) + '</span><span>' + esc(item.title) + '</span>' + icon('out'),
        'row',
      )
    })
    const label = t.search + ' · ' + t[catalog]
    return (
      '<div class="search">' +
      icon('search') +
      '<input type="search" maxlength="160" aria-label="' +
      label +
      '" placeholder="' +
      label +
      '" value="' +
      esc(query) +
      '"><button class="clear">' +
      t.clear +
      '</button></div><div class="filters">' +
      groups
        .map((key) => '<button class="pick" data-category="' + key + '">' + words(key) + '</button>')
        .join('') +
      '</div><div id="list" class="' +
      (articles ? 'rows' : software ? 'tools' : 'grid') +
      '">' +
      cards.join('') +
      '</div><div class="empty" hidden>' +
      t.empty +
      '<button class="clear button">' +
      t.clear +
      '</button></div>'
    )
  }
  function filter(save = false) {
    const q = query.trim().toLowerCase()
    let count = 0
    $$('#list > *').forEach((el, i) => {
      el.hidden =
        (category !== 'all' && category !== items[i].group) || !el.textContent.toLowerCase().includes(q)
      if (!el.hidden) count++
    })
    for (const btn of $$('.pick')) btn.setAttribute('aria-pressed', btn.dataset.category === category)
    $('.counter').textContent = number(count) + ' / ' + number(items.length)
    $('.empty').hidden = count !== 0
    $('.search .clear').hidden = !query && category === 'all'
    if (save) {
      const u = new URL(location.href)
      for (const [k, v] of [
        ['group', category === 'all' ? '' : category],
        ['q', query],
      ])
        v ? u.searchParams.set(k, v) : u.searchParams.delete(k)
      try {
        history.replaceState(null, '', u)
      } catch {}
    }
    jumpState()
  }
  function render() {
    const expanded = $$('details[open]').map((el) => el.parentElement.id)
    lang = language()
    root.lang = lang === 'zhHant' ? 'zh-Hant' : lang === 'zh' ? 'zh-Hans' : lang
    t = ui[lang]
    page = translations?.[lang] || { title: t.docsTitle, description: t.docsIntro }
    document.title = repo + ' · ' + page.title
    $('h1').textContent = page.title
    $('.hero p').textContent = page.description
    const linkButtons = links
      .map(({ url, key }) => anchor(url, words(key) + icon('out'), 'button'))
      .join('')
    $('.actions').innerHTML =
      anchor('#' + (catalog || 'features'), t[catalog || 'features'] + icon('down'), 'button primary') +
      linkButtons
    controls = features.map((url, i) => ({
      name: kind === 'docs' ? ['Git', 'iOS · IM', t.chain][i] : page.features[i].name,
      url,
    }))
    select(active)
    for (const id of ['next', 'prev', 'top', 'bottom']) {
      const el = $('#' + id)
      el.setAttribute('aria-label', t[id])
      el.innerHTML = icon(({ top: 'up', bottom: 'down' })[id] || id)
    }
    canvas.title = t.rotate
    canvas.setAttribute('aria-label', t.rotate)
    buttons()
    const groups = []
    if (catalog) groups.push([catalog, catalogHtml()])
    if (page.features)
      for (const key of ['features', 'steps']) {
        const cards = page[key].map(({ name, description }, i) => {
          const html =
            '<div class="num">' +
            number(i + 1) +
            '</div><h3>' +
            esc(name) +
            (key === 'features' ? icon('out') : '') +
            '</h3><p>' +
            withCode(description) +
            '</p>'
          return (
            '<article class="tile">' +
            (key === 'features' ? anchor(features[i], html) : html) +
            '</article>'
          )
        })
        groups.push([key, '<div class="grid">' + cards.join('') + '</div>'])
      }
    groups.push([
      'storage',
      '<p class="info">' +
        t.storageText +
        ' · ' +
        anchor('./Vendor/LICENSE', 'Three.js 0.187.0 ↗') +
        '</p>',
    ])
    $('nav').innerHTML = groups.map(([key]) => anchor('#' + key, t[key])).join('')
    $('#sections').innerHTML = groups
      .map(
        ([key, html], i) =>
          '<section id="' +
          key +
          '"><div class="line"><span class="num">/' +
          number(i + 1) +
          '</span><h2>' +
          t[key] +
          '</h2>' +
          (key === catalog ? '<span class="counter" aria-live="polite"></span>' : '') +
          '</div>' +
          html +
          '</section>',
      )
      .join('')
    if (catalog) {
      for (const id of expanded) $('#' + id + ' details').open = true
      const input = $('.search input')
      input.oninput = () => {
        query = input.value
        filter(true)
      }
      for (const btn of $$('.pick'))
        btn.onclick = () => {
          category = btn.dataset.category
          filter(true)
        }
      for (const btn of $$('.clear'))
        btn.onclick = () => {
          query = input.value = ''
          category = 'all'
          filter(true)
          input.focus()
        }
      filter()
    }
    $('#footer').innerHTML =
      anchor(source, 'GitHub · ' + repo + ' ↗') + anchor(source + '#readme', 'README ↗')
    jumpState()
  }
  system.addEventListener('change', appearance)
  addEventListener('languagechange', () => {
    if (prefs.language === 'system') render()
  })
  addEventListener('storage', (e) => {
    for (const key in prefs)
      if (e.key === pref(key)) {
        prefs[key] = valid(key, e.newValue)
        appearance()
        render()
      }
  })
  appearance()
  render()
  try {
    scene = window.createStack(canvas, kind, select)
    scene(active)
  } catch {
    canvas.tabIndex = -1
  }
  if (location.hash)
    requestAnimationFrame(() => {
      const target = document.getElementById(location.hash.slice(1))
      if (target?.classList.contains('tool')) target.querySelector('details').open = true
      target?.scrollIntoView()
    })
})()
