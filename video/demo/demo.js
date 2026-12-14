// The homepage's live demo: Quill's real editor.html, live, inside the stage's rebuilt window
// (docs/superpowers/plans/2026-12-07-live-demo.md). The window's markup is already in the page (the build
// puts it there); this script drives it: a stub for the app's side of the editor's bridge, the sidebar, the
// inspector panes and publishing. Nothing is sent anywhere: the page's CSP blocks any request off it.
//
// The CSP also rules out eval, so the demo reaches the editor only through its window.* functions and DOM.
// A classic script: Story, Photos and STILLS are read by bare identifier.

const $ = sel => document.querySelector(sel)
const $$ = sel => [...document.querySelectorAll(sel)]
const css = (el, props) => Object.assign(el.style, props)
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c])

// The editor iframe's window, once its editor exists.
let editorWin = null

const DARK = matchMedia('(prefers-color-scheme: dark)')

// The demo's media: the generated photos, with IDs from 1000 (the stage uses 900, the seed real attachments).
function mediaLookup(key) {
  const item = Story.media.find(m => m.key === key)
  return { id: 1000 + item.photo, src: Photos.library[item.photo] }
}

// A frame, or 100 ms where frames don't come (a background tab, an offscreen web view), as EditorDriver.settled does.
const nextFrame = win => new Promise(resolve => {
  win.requestAnimationFrame(() => resolve())
  setTimeout(resolve, 100)
})

function editorReady(frame) {
  return new Promise(resolve => {
    const poll = () => {
      const w = frame.contentWindow
      if (w?.document?.readyState === 'complete' && typeof w.setContent === 'function') resolve(w)
      else setTimeout(poll, 30)
    }
    poll()
  })
}

// The app's side of the bridge. The editor calls a few handlers without ?. (it always runs inside Quill), so
// those must exist; the rest are looked up with ?., and a missing one lets the editor's own fallback run.
const handlers = {
  checkSpelling: () => {},
  triggerGenerate: () => {},
  triggerEvaluate: () => evaluate(),
  // The editor posts the content and its footnotes 500 ms after each edit, as it does to Quill.
  contentChanged: html => {
    posted.html = html
    editorWin.setBodyDirty(true)
  },
  footnotesChanged: footnotes => { posted.footnotes = footnotes },
  // The Outline pane's list and current block, posted while setOutlineActive(true).
  outlineChanged: message => outline.onChanged(message),
  outlineCurrent: index => outline.onCurrent(index),
  // The toolbar's Image button: Quill opens its media picker; the demo shows the story's photos.
  // (After the press that asked for it, which would otherwise close it again on its way to the document.)
  insertImage: () => setTimeout(openImagePicker),
  // A pasted or dropped image: Quill uploads it and swaps in the site's URL. Here nothing is uploaded, so
  // the image keeps its own data URL, as if the upload had finished, with no media ID. (The story's own
  // photos are files on the site, not data: URLs, so the editor never sends them here.)
  uploadPastedImages: ({ images }) => {
    for (const { token, dataURL } of images) {
      if (token != null) editorWin.resolvePastedImage(token, dataURL, 0)
      else editorWin.insertImage(dataURL, 0, '', null, '')
    }
  },
}

// The loaded item's content as the editor last posted it (Quill's own copy of it, in the app).
const posted = { html: '', footnotes: '[]' }

// The Outline pane (outline-panel.js), made once the editor exists.
let outline = null

function installBridge(w) {
  const messageHandlers = {}
  for (const [name, fn] of Object.entries(handlers)) messageHandlers[name] = { postMessage: body => fn(body) }
  const value = { messageHandlers }
  try { w.webkit = value } catch (e) {}
  if (w.webkit?.messageHandlers !== messageHandlers) Object.defineProperty(w, 'webkit', { value, configurable: true })
  if (!w.webkit?.messageHandlers?.checkSpelling) throw new Error('could not install the editor bridge')
}

// Controls that call the app and have nothing behind them in a browser: hidden, not dead. (Link opens
// Quill's link sheet; the editor has no fallback for it.)
const HIDE_CSS = `
  [data-cmd="gallery"], [data-cmd="link"], #btn-spell, #btn-generate,
  .gallery-card-hint button, .passthrough-card-hint button,
  #insert-menu [data-insert="customHTML"] { display: none !important; }
`

function hideHostless(w) {
  const style = w.document.createElement('style')
  style.textContent = HIDE_CSS
  w.document.head.appendChild(style)
}

// The editor's fonts with the demo's stand-ins (fonts/fonts.css) before the generic family, so a computer
// without Apple's fonts gets Inter and IBM Plex Mono rather than Segoe UI and Consolas. Each rule keeps
// editor.html's own selector and list, so a Mac shows what Quill shows. editor.html isn't edited: the app
// loads it too.
const FONT_CSS = `
  body { font-family: -apple-system, BlinkMacSystemFont, "Inter", "Segoe UI", sans-serif; }
  :where(button, input, select, textarea) { font-family: inherit; }
  #toolbar .tb-code-text, #toolbar .tb-inline-code, .heading-menu-key, #code-editor,
  .ProseMirror pre.wp-block-preformatted { font-family: "SF Mono", Menlo, "IBM Plex Mono", monospace; }
  .ProseMirror code { font-family: "SF Mono", "IBM Plex Mono", monospace; }
`

// Resolves once the stand-ins' @font-face rules are in, so document.fonts.ready covers them.
function useStandInFonts(w) {
  const doc = w.document
  const link = doc.createElement('link')
  link.rel = 'stylesheet'
  link.href = '../fonts/fonts.css'
  const loaded = new Promise(resolve => {
    link.onload = resolve
    link.onerror = resolve
  })
  doc.head.appendChild(link)
  const style = doc.createElement('style')
  style.textContent = FONT_CSS
  doc.head.appendChild(style)
  return loaded
}

// Esc in the editor, with nothing of the editor's or the window's open to close, hands keyboard focus to
// the homepage's Reset button, so the editor never traps a keyboard user. Whether one of the editor's
// menus, bars or popovers was open is read before its own handlers run, since they close it on this very
// key. defaultPrevented can't tell: ProseMirror prevents the default of every Esc (and Enter) it sees.
const EDITOR_ESC_TARGETS = '#heading-menu.visible, #insert-menu.visible, #table-size-menu.visible, #embed-menu.visible, #find-bar.visible, #inline-image-popover.visible'

function escapeToPage(doc) {
  let editorOpen = false
  doc.addEventListener('keydown', event => {
    if (event.key === 'Escape') editorOpen = !!doc.querySelector(EDITOR_ESC_TARGETS)
  }, true)
  doc.addEventListener('keydown', event => {
    if (event.key !== 'Escape' || editorOpen) return
    if ($('#window .menu.open, #ai-bar.open')) return
    window.parent.postMessage({ type: 'quill-demo-escape' }, '*')
  })
}

function followTheme() {
  editorWin.setDarkMode(DARK.matches)
}

// The top of a top-level block in #editor-wrap's scroll space.
function blockTop(index) {
  const wrap = editorWin.document.getElementById('editor-wrap')
  const block = editorWin.document.querySelector('.ProseMirror').children[index]
  return block.getBoundingClientRect().top - wrap.getBoundingClientRect().top + wrap.scrollTop
}

function imagesLoaded(doc) {
  return Promise.all([...doc.images].map(img => img.complete ? null : new Promise(r => { img.onload = img.onerror = r })))
}

// The sidebar, the content column and the title row, drawn from the model's state.

let state = null
// The item the editor holds now (it keeps it while the masthead or the media grid shows).
let loadedKey = null

const DOT = { local: '#6c63c9', draft: '#d99a2b', publish: '#3e9e63' }
const SEARCH = { posts: 'Search Posts', pages: 'Search Pages', drafts: 'Search Drafts', media: 'Search Media' }

function renderLists() {
  for (const list of ['posts', 'pages', 'drafts']) {
    $(`.side-list[data-list="${list}"]`).innerHTML = state.lists[list].map(key => {
      const item = state.items[key]
      return `<div class="row${key === state.opened[list] ? ' selected' : ''}" data-key="${esc(key)}" role="button" tabindex="0"${key === state.opened[list] ? ' aria-current="true"' : ''}>
        <div class="row-title">${esc(item.title)}</div>
        <div class="row-meta"><i class="dot" style="background:${DOT[item.status]}"></i>${esc(item.meta)}</div>
      </div>`
    }).join('')
  }
}

function renderTab() {
  const tab = state.tab
  $$('.tab').forEach(el => el.classList.toggle('selected', el.dataset.tab === tab))
  $('#search-label').textContent = SEARCH[tab]
  $('#sidebar').classList.toggle('has-filter', tab === 'posts')
  $$('.side-list').forEach(list => css(list, { display: list.dataset.list === tab ? 'block' : 'none' }))
  $('#window').classList.toggle('media-mode', tab === 'media')
}

// The status badge Quill draws beside a title, for the masthead's rows.
function badge(status) {
  return `<i class="sf sf-status-${status === 'publish' ? 'publish' : status} st st-${status} mh-badge"></i>`
}

// MastheadView: what Quill shows in a list with nothing open.
function renderMasthead(tab) {
  const icon = Photos.library[Story.media.find(m => m.key === 'frozen-tarn').photo]
  const leads = DemoModel.leads(state, tab)
  $('#masthead-view').innerHTML = `
    <div class="mh">
      <div class="mh-head">
        <img class="mh-icon" src="${icon}" alt="">
        <div><div class="mh-name">${esc(Story.site.name)}</div><div class="mh-host">${esc(Story.site.host)}</div></div>
      </div>
      ${leads.length ? `<div class="mh-group">
        <div class="mh-label">Continue Writing</div>
        <div class="mh-rows">${leads.map(lead => {
          const item = state.items[lead.key]
          return `<div class="mh-row" data-key="${esc(lead.key)}" role="button" tabindex="0">
            ${badge(item.status)}
            <div class="mh-text"><div class="mh-title">${esc(item.title)}</div><div class="mh-detail">${esc(lead.detail)}</div></div>
            <svg class="mh-chev" viewBox="0 0 10 10"><path d="m3.5 1.8 3.2 3.2-3.2 3.2"/></svg>
          </div>`
        }).join('')}</div>
      </div>` : ''}
    </div>`
}

function renderTitle(item) {
  $('#window').dataset.status = item.status
  $('#post-title-text').textContent = item.title
}

// Post Settings' Status, per item: what its popup holds until the item is saved.
const settingsStatus = {}
const statusOf = key => settingsStatus[key] ?? (state.items[key].status === 'publish' ? 'publish' : 'draft')

// The toolbar's save button: its icon and title follow the status Post Settings holds (publishButton).
function renderToolbar() {
  if (!state.openKey) return
  const item = state.items[state.openKey]
  const button = DemoModel.publishButton(item, statusOf(item.key))
  $('#window').dataset.publishIcon = button.icon
  $('#btn-save-wp i').className = `sf sf-${button.icon}`
  $('#tooltip').textContent = button.title
  for (const id of ['#btn-save-wp', '#btn-publish']) $(id).setAttribute('aria-label', button.title)
}

// Quill's inspector column: .inspectorColumnWidth(min: 260, ideal: 300, max: 400).
const INSPECTOR_W = 300
const PANES = { settings: '#settings-panel', evaluate: '#eval-panel', outline: '#outline-panel', media: '#media-panel' }

function renderInspector() {
  const pane = state.inspector
  css($('#inspector'), { width: pane ? `${INSPECTOR_W}px` : '0px' })
  for (const [name, sel] of Object.entries(PANES)) $(sel).classList.toggle('open', pane === name)
  $('#btn-inspector').classList.toggle('active', pane === 'settings' || pane === 'media')
  $('#btn-outline').classList.toggle('active', pane === 'outline')
  if (pane === 'settings') renderSettings()
  // Quill tells the editor while Evaluate is open, so its toolbar button shows as active, and while the
  // Outline is, so it posts the list.
  setEvaluateOpen(pane === 'evaluate')
  if (pane !== 'evaluate') clearTimeout(evalTimer)
  outline.setOpen(pane === 'outline')
}

// Post Settings, display only but for Status: the trip post's categories and tags, nothing for the others.
function renderSettings() {
  const key = state.openKey
  const trip = key === Story.post.key
  $('#status-value').textContent = DemoModel.statusLabel(statusOf(key))
  $('#categories').innerHTML = Story.categories.map(c =>
    `<div class="check${trip && Story.post.categories.includes(c) ? ' on' : ''}"><i></i>${esc(c)}</div>`).join('')
  $('#tags').innerHTML = trip ? Story.post.addTags.map(t => `<span class="token">${esc(t)}</span>`).join('') : ''
}

// The Status popup's menu: Draft and Published; the others are listed as the app lists them, disabled.
function openStatusMenu() {
  const menu = $('#status-menu')
  const popup = $('#status-popup').getBoundingClientRect()
  const win = $('#window').getBoundingClientRect()
  css(menu, { left: `${popup.left - win.left - 6}px`, top: `${popup.top - win.top - 6}px` })
  const current = statusOf(state.openKey)
  menu.querySelectorAll('.item').forEach(item => {
    const enabled = item.dataset.status === 'draft' || item.dataset.status === 'publish'
    item.classList.toggle('disabled', !enabled)
    if (enabled) item.removeAttribute('aria-disabled')
    else item.setAttribute('aria-disabled', 'true')
    item.classList.toggle('checked', item.dataset.status === current)
  })
  menu.classList.add('open')
}

function closeMenus() {
  $$('#window .menu.open').forEach(menu => menu.classList.toggle('open', false))
}

let toastTimer = null
function showToast(text) {
  $('#toast-text').textContent = text
  $('#toast').classList.add('open')
  clearTimeout(toastTimer)
  toastTimer = setTimeout(() => $('#toast').classList.toggle('open', false), 2500)
}

// After a save: the item's new saved content is the change bars' baseline, and nothing is dirty.
function afterSave(result) {
  state = result.state
  delete settingsStatus[state.openKey]
  const saved = state.items[state.openKey].saved
  editorWin.setChangeBaseline(saved.html, saved.footnotes)
  editorWin.setBodyDirty(false)
  showToast(result.toast)
  render()
}

// A save keeps a Shorter result waiting for Accept or Discard, as Quill does: the rewrite is in the post, so it
// is saved, and the bar stays.
function saveToWordPress() {
  stashLoaded({ keepAI: true })
  afterSave(DemoModel.save(state, state.openKey, statusOf(state.openKey)))
}

function saveLocally() {
  stashLoaded({ keepAI: true })
  afterSave(DemoModel.saveLocally(state, state.openKey))
}

// The media library: newest upload first, as Quill lists it.
function renderMediaGrid() {
  $('#media-grid').innerHTML = Story.uploads.slice().reverse().map(item => `
    <div class="tile" data-key="${esc(item.key)}" role="button" tabindex="0" aria-label="${esc(item.title)}"><img src="${Photos.library[item.photo]}" alt=""><span>${esc(item.title)}</span></div>`).join('')
}

// The media inspector, display only (MediaDetailView). Size and date are the still's, for every photo.
function selectMedia(key) {
  const item = Story.media.find(m => m.key === key)
  $$('#media-grid .tile').forEach(tile => tile.classList.toggle('selected', tile.dataset.key === key))
  $('#mi-title').textContent = item.title
  $('#mi-alt').textContent = item.alt
  $('#mi-caption').textContent = item.caption
  $('#mi-file').textContent = `${item.key}.png`
  $('#mi-url').textContent = `https://${Story.site.host}/wp-content/uploads/2026/10/${item.key}.png`
  $('#mi-size').textContent = '3.6 MB'
  $('#mi-date').textContent = 'Oct 9, 2026 at 6:12 PM'
  if (state.inspector !== 'media') state = DemoModel.toggleInspector(state, 'media')
  renderInspector()
}

// Evaluate and Make Shorter replay what Claude wrote about the trip post earlier (Story.ai, recorded from
// the real app). Nothing is sent; the copy says so.

const EVAL_NOTE = 'A review Claude wrote of this post earlier, replayed here. Nothing you type is sent.'
const AI_CAPTION = 'Claude’s earlier rewrite, replayed'
let evalTimer = null

function setEvaluateOpen(open) {
  editorWin.setEvaluationPanelOpen(open)
}

// The Evaluate pane: "Reviewing…" for a moment, then the recorded review, as timeline.js's setupStory lays it out.
function evaluate() {
  if (state.inspector !== 'evaluate') state = DemoModel.toggleInspector(state, 'evaluate')
  renderInspector()
  const ev = Story.ai.evaluation
  css($('#eval-loading'), { display: 'flex' })
  css($('#eval-body'), { display: 'none' })
  $('#eval-footer').classList.add('busy')
  clearTimeout(evalTimer)
  evalTimer = setTimeout(() => {
    $('#eval-body').innerHTML = `<p class="eval-note">${esc(EVAL_NOTE)}</p><p>${esc(ev.summary)}</p><ol>${ev.items.map(i => `<li>${esc(i)}</li>`).join('')}</ol>
      <div class="eval-rows"><div>Fixes<span>${ev.counts.fixes}<i class="sf sf-row-chevron"></i></span></div><div>Ideas<span>${ev.counts.ideas}<i class="sf sf-row-chevron"></i></span></div><div>Facts to Check<span>${ev.counts.facts}<i class="sf sf-row-chevron"></i></span></div></div>`
    css($('#eval-loading'), { display: 'none' })
    css($('#eval-body'), { display: 'block' })
    $('#eval-footer').classList.remove('busy')
  }, 1500)
}

// Make Shorter's replay: pending, then the recorded rewrite over the whole opening paragraph, with Accept and Discard.
let shorterTimer = null
let aiActive = false

function aiBar(open) {
  $('#ai-bar').classList.toggle('open', open)
}

// Ends a Make Shorter replay that is waiting or showing its result, putting the paragraph back.
function discardAI() {
  clearTimeout(shorterTimer)
  if (!aiActive) return
  aiActive = false
  editorWin.discardAIResult()
  aiBar(false)
}

async function makeShorter() {
  // The whole paragraph, whatever the pointer selected: showAIResult replaces only the pending selection.
  // Selected through the editor itself; a DOM selection reaches ProseMirror only some frames later.
  const editor = editorWin._tiptapEditor
  const paragraph = editorWin.document.querySelector(`.ProseMirror > :nth-child(${Story.post.shorterIndex + 1})`)
  const from = editor.view.posAtDOM(paragraph, 0)
  editor.chain().focus().setTextSelection({ from, to: from + paragraph.textContent.length }).run()
  await nextFrame(editorWin)
  const op = editorWin.beginAIOperation()
  if (!op || op.busy) return
  aiActive = true
  shorterTimer = setTimeout(() => {
    if (!aiActive) return
    if (editorWin.showAIResult(`<p>${esc(Story.ai.shorter.result)}</p>`) === null) return discardAI()
    aiBar(true)
  }, 1200)
}

// The editor's right-click menu: the stage's, at the pointer. Cut and Copy work; Make Shorter only on the
// trip post's untouched opening paragraph; the rest are shown disabled.
function openContextMenu(event) {
  event.preventDefault()
  closeMenus()
  const menu = $('#context-menu')
  const block = event.target.closest?.(`.ProseMirror > :nth-child(${Story.post.shorterIndex + 1})`)
  const shorter = !!block && !aiActive && DemoModel.shorterAvailable(Story, state.openKey, block.textContent)
  const enabled = { Cut: true, Copy: true, 'Make Shorter': shorter }
  menu.querySelectorAll('.item').forEach(item => {
    const on = !!enabled[item.textContent.trim()]
    item.classList.toggle('disabled', !on)
    if (on) item.removeAttribute('aria-disabled')
    else item.setAttribute('aria-disabled', 'true')
  })
  const frame = $('#editor-frame').getBoundingClientRect()
  const win = $('#window').getBoundingClientRect()
  menu.classList.add('open')
  const x = Math.min(frame.left - win.left + event.clientX + 2, win.width - menu.offsetWidth - 6)
  const y = Math.min(frame.top - win.top + event.clientY + 2, win.height - menu.offsetHeight - 6)
  css(menu, { left: `${x}px`, top: `${y}px` })
}

function wireAI() {
  editorWin.document.addEventListener('contextmenu', openContextMenu)
  // A press on the menu must not take focus from the editor, or Cut and Copy would have nothing to act on.
  $('#context-menu').addEventListener('mousedown', event => event.preventDefault())
  $('#context-menu').addEventListener('click', event => {
    const item = event.target.closest('.item')
    if (!item || item.classList.contains('disabled')) return
    const label = item.textContent.trim()
    closeMenus()
    if (label === 'Cut' || label === 'Copy') editorWin.document.execCommand(label.toLowerCase())
    if (label === 'Make Shorter') makeShorter()
  })
  $('#ai-bar').insertAdjacentHTML('afterbegin', `<span class="ai-caption">${esc(AI_CAPTION)}</span>`)
  $('#ai-accept').addEventListener('click', () => {
    aiActive = false
    editorWin.acceptAIResult()
    aiBar(false)
  })
  $('#ai-discard').addEventListener('click', discardAI)
  $('#eval-footer .btn').addEventListener('click', () => { if (!$('#eval-footer').classList.contains('busy')) evaluate() })
}

// Insert Image: a small picker of the story's photos under the editor's Image button. It is a .menu, so
// Esc, a press elsewhere and every redraw close it as they close the window's other menus.
function openImagePicker() {
  let picker = $('#image-picker')
  if (!picker) {
    picker = document.createElement('div')
    picker.id = 'image-picker'
    picker.className = 'menu'
    picker.setAttribute('role', 'dialog')
    picker.setAttribute('aria-label', 'Insert Image')
    picker.innerHTML = `<div class="picker-grid">${Story.media.map(item => `
      <button type="button" class="picker-tile" data-key="${esc(item.key)}">
        <img src="${Photos.library[item.photo]}" alt=""><span>${esc(item.title)}</span>
      </button>`).join('')}</div>`
    picker.addEventListener('click', event => {
      const tile = event.target.closest('.picker-tile')
      if (!tile) return
      const item = Story.media.find(m => m.key === tile.dataset.key)
      closeMenus()
      editorWin.insertImage(Photos.library[item.photo], 1000 + item.photo, item.alt, null, item.caption)
    })
    $('#window').appendChild(picker)
  }
  const frame = $('#editor-frame').getBoundingClientRect()
  const button = editorWin.document.querySelector('[data-cmd="image"]').getBoundingClientRect()
  const win = $('#window').getBoundingClientRect()
  const left = Math.min(frame.left - win.left + button.left, win.width - 360 - 8)
  css(picker, { left: `${left}px`, top: `${frame.top - win.top + button.bottom + 6}px` })
  closeMenus()
  picker.classList.add('open')
  picker.querySelector('.picker-tile').focus()
}

// Keeps the visitor's edits to the item the editor holds. As Quill does before switching posts:
// flushContent returns the last half-second's typing not yet posted, else the last post stands.
// (pushContentToSwift would lose the footnotes: after an edit it extracts them from content that has
// already had them taken out.)
function currentContent() {
  const pending = editorWin.flushContent()
  // A flush cancels the post it stands for, so it is the posted copy from now on.
  if (pending) {
    posted.html = pending.html
    posted.footnotes = pending.footnotes
  }
  return { ...posted }
}

function stashLoaded({ keepAI = false } = {}) {
  if (!loadedKey) return
  // Leaving the post discards a Shorter result still waiting for Accept or Discard, so it is never stashed
  // (Quill dismisses it on a post switch too).
  if (!keepAI) discardAI()
  state = DemoModel.stash(state, loadedKey, currentContent())
}

// Loads an item into the editor. setContent clears the undo history (never keepHistory: Cmd+Z must not
// undo the load), then the change bars measure against the item as saved.
function load(key) {
  const content = DemoModel.contentOf(state, key)
  const saved = state.items[key].saved
  editorWin.setContent(content.html, content.footnotes)
  posted.html = content.html
  posted.footnotes = content.footnotes
  editorWin.setChangeBaseline(saved.html, saved.footnotes)
  editorWin.setBodyDirty(!!state.stash[key])
  // The AI toolbar buttons show only where there is a recording to replay.
  editorWin.setAIEnabled(DemoModel.aiEnabled(Story, key))
  loadedKey = key
}

// Draws the current state: the tab, its list, the editor, the media grid or the masthead, and the inspector.
function render() {
  closeMenus()
  renderTab()
  renderLists()
  const win = $('#window')
  if (state.tab === 'media') {
    win.dataset.view = 'media'
  } else if (state.openKey) {
    if (loadedKey !== state.openKey) load(state.openKey)
    renderTitle(state.items[state.openKey])
    renderToolbar()
    win.dataset.view = 'editor'
  } else {
    renderMasthead(state.tab)
    win.dataset.view = 'masthead'
  }
  renderInspector()
}

function showTab(tab) {
  stashLoaded()
  state = DemoModel.showTab(state, tab)
  render()
}

function openItem(key) {
  stashLoaded()
  state = DemoModel.open(state, key)
  render()
}

// Keyboard access: every control the demo makes live is a named, focusable button, and Enter or Space
// presses it. A press that redraws its list puts focus back on the same item.
const KEYBOARD_CONTROLS = {
  '.tab[data-tab="posts"]': 'Posts', '.tab[data-tab="pages"]': 'Pages', '.tab[data-tab="drafts"]': 'Drafts', '.tab[data-tab="media"]': 'Media',
  '#btn-save-local': 'Save Locally', '#btn-save-wp': 'Save to WordPress', '#btn-publish': 'Publish',
  '#btn-outline': 'Outline', '#btn-inspector': 'Inspector', '#status-popup': 'Status',
  '#ai-accept': 'Accept', '#ai-discard': 'Discard', '#eval-footer .btn': 'Re-evaluate',
}

function wireKeyboard() {
  for (const [sel, label] of Object.entries(KEYBOARD_CONTROLS)) {
    const el = $(sel)
    el.setAttribute('role', 'button')
    el.setAttribute('tabindex', '0')
    if (!el.hasAttribute('aria-label')) el.setAttribute('aria-label', label)
  }
  $$('#status-menu .item[data-status]').forEach(item => {
    item.setAttribute('role', 'menuitem')
    item.setAttribute('tabindex', '0')
  })
  // ↑ and ↓ move between the Status menu's enabled items, as in a native menu.
  $('#status-menu').addEventListener('keydown', event => {
    if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return
    event.preventDefault()
    const items = $$('#status-menu .item[data-status]')
    const at = items.indexOf(document.activeElement)
    items[(at + (event.key === 'ArrowDown' ? 1 : items.length - 1)) % items.length].focus()
  })
  document.addEventListener('keydown', event => {
    if (event.key !== 'Enter' && event.key !== ' ') return
    const el = event.target.closest?.('#window [role="button"], #window [role="menuitem"]')
    if (!el || event.target.closest('.ol-list')) return
    event.preventDefault()
    const key = el.dataset.key
    const list = el.closest('.side-list, #masthead-view, #media-grid')
    el.click()
    if (el.id === 'status-popup' && $('#status-menu').classList.contains('open')) {
      ($('#status-menu .item.checked') || $('#status-menu .item[data-status]')).focus()
    } else if (el.closest('#status-menu')) {
      $('#status-popup').focus()
    } else if (key && !el.isConnected) {
      // The row was redrawn: focus its new copy, in its own list or the one it moved to.
      ;(list?.isConnected ? list : document).querySelector(`[data-key="${CSS.escape(key)}"]`)?.focus()
    }
  })
}

function wireChrome() {
  $$('.tab').forEach(el => el.addEventListener('click', () => showTab(el.dataset.tab)))
  $('#sidebar').addEventListener('click', event => {
    const row = event.target.closest('.side-list .row')
    if (row) openItem(row.dataset.key)
  })
  $('#masthead-view').addEventListener('click', event => {
    const row = event.target.closest('.mh-row')
    if (row) openItem(row.dataset.key)
  })
  $('#media-grid').addEventListener('click', event => {
    const tile = event.target.closest('.tile')
    if (tile) selectMedia(tile.dataset.key)
  })
  $('#btn-inspector').addEventListener('click', () => toggleInspector(state.tab === 'media' ? 'media' : 'settings'))
  $('#btn-outline').addEventListener('click', () => toggleInspector('outline'))
  $('#btn-save-wp').addEventListener('click', saveToWordPress)
  $('#btn-publish').addEventListener('click', saveToWordPress)
  $('#btn-save-local').addEventListener('click', saveLocally)
  for (const id of ['#btn-save-wp', '#btn-publish']) {
    $(id).addEventListener('mouseenter', () => $('#tooltip').classList.add('open'))
    $(id).addEventListener('mouseleave', () => $('#tooltip').classList.toggle('open', false))
  }

  $('#status-popup').addEventListener('click', () => {
    if ($('#status-menu').classList.contains('open')) closeMenus()
    else openStatusMenu()
  })
  $('#status-menu').addEventListener('click', event => {
    const item = event.target.closest('.item')
    if (!item || item.classList.contains('disabled')) return
    settingsStatus[state.openKey] = item.dataset.status
    closeMenus()
    renderSettings()
    renderToolbar()
  })
  // A press anywhere else, or Esc, closes an open menu (in the window or in the editor).
  document.addEventListener('mousedown', event => {
    if (!event.target.closest('.menu, #status-popup')) closeMenus()
  })
  editorWin.document.addEventListener('mousedown', closeMenus)
  for (const doc of [document, editorWin.document]) {
    doc.addEventListener('keydown', event => {
      if (event.key === 'Escape' && $('#window .menu.open')) {
        closeMenus()
        event.stopPropagation()
      }
    }, true)
  }
}

function toggleInspector(pane) {
  state = DemoModel.toggleInspector(state, pane)
  closeMenus()
  renderInspector()
}

async function start() {
  editorWin = await editorReady($('#editor-frame'))
  installBridge(editorWin)
  hideHostless(editorWin)
  const fontsIn = useStandInFonts(editorWin)
  escapeToPage(editorWin.document)
  followTheme()
  DARK.addEventListener('change', () => {
    discardAI()
    followTheme()
  })
  // The list's selection turns grey while the editor has focus, as it does in Quill.
  editorWin.addEventListener('focus', () => $('#window').classList.add('editor-focused'))
  editorWin.addEventListener('blur', () => $('#window').classList.remove('editor-focused'))

  state = DemoModel.createState(Story, mediaLookup)
  // Esc or Return in the list hands keyboard focus to the editor, at the caret the list placed.
  outline = OutlinePanel.create($('#outline-panel'), editorWin, {
    onFocusEditor: () => {
      editorWin.outlineHoldSelection()
      editorWin.focus()
      editorWin.outlineFocusEditor()
    },
  })
  renderMediaGrid()
  wireChrome()
  wireAI()
  wireKeyboard()
  render()

  // The hero still's scroll: its block, less its offset (video/stills.js).
  // The stand-in fonts change line breaks, so they load before the scroll is measured.
  await fontsIn
  await editorWin.document.fonts.ready
  await imagesLoaded(editorWin.document)
  await nextFrame(editorWin)
  const { block, offset } = STILLS.hero.scroll
  editorWin.document.getElementById('editor-wrap').scrollTop = Math.round(blockTop(block) - offset)

  await document.fonts.ready
  await nextFrame(window)
  await nextFrame(window)
  window.parent.postMessage({ type: 'quill-demo-ready' }, '*')
}

start()
