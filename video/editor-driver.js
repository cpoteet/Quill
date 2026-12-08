const EditorDriver = (() => {
  let frame, win, doc, ed, wrap, overlay, caretEl, pendingStyle, insertMenu, insertButton, dropOverlay
  let lastKey = null
  let base = null
  let barsKey = null
  let selEls = []

  const OVERLAY_CSS = `
    *, *::before, *::after { transition: none !important; animation: none !important; }
    body:not(.dark) #heading-menu, body:not(.dark) #insert-menu { background: #fff; }
    body.dark #heading-menu, body.dark #insert-menu { background: #2c2a2b; }
    .ProseMirror { caret-color: transparent; }
    .ProseMirror ::selection { background: transparent; }
    #editor-wrap { position: relative; }
    #video-overlay { position: absolute; left: 0; top: 0; width: 0; height: 0; pointer-events: none; z-index: 5; }
    .video-sel { position: absolute; background: rgba(199, 119, 0, 0.3); mix-blend-mode: multiply; border-radius: 2px; }
    .video-caret { position: absolute; width: 1.5px; background: #bf801e; }
    body.dark .video-sel { background: rgba(191, 128, 30, 0.4); mix-blend-mode: normal; }
    body.dark .video-caret { background: #eea737; }
  `

  function loaded(el) {
    return new Promise(resolve => {
      const ready = () => el.contentWindow?.document?.readyState === 'complete' && el.contentWindow.eval('typeof editor') === 'object'
      const poll = () => (ready() ? resolve() : setTimeout(poll, 30))
      poll()
    })
  }

  async function init(frameEl) {
    frame = frameEl
    await loaded(frame)
    win = frame.contentWindow
    doc = win.document
    ed = win.eval('editor')
    // Quill's Swift side tells the editor its appearance (EditorCoordinator: setDarkMode); the stage does
    // the same from the page's own appearance, which the renderer sets (Light for the video).
    win.setDarkMode?.(window.matchMedia('(prefers-color-scheme: dark)').matches)
    ed.view.dom.setAttribute('spellcheck', 'false')
    doc.getElementById('ai-toolbar-group').style.display = ''
    const style = doc.createElement('style')
    style.textContent = OVERLAY_CSS
    doc.head.appendChild(style)
    pendingStyle = doc.createElement('style')
    doc.head.appendChild(pendingStyle)
    wrap = doc.getElementById('editor-wrap')
    overlay = doc.createElement('div')
    overlay.id = 'video-overlay'
    wrap.appendChild(overlay)
    caretEl = doc.createElement('div')
    caretEl.className = 'video-caret'
    overlay.appendChild(caretEl)
    insertMenu = doc.getElementById('insert-menu')
    insertButton = doc.getElementById('insert-button')
    dropOverlay = doc.getElementById('drop-overlay')
    // The editor closes its paragraph and insert menus whenever #editor-wrap scrolls or its window
    // resizes. A frame seeked to on its own does both while it settles, which would close a menu the
    // frame has open; frames rendered in order never do mid-menu. Put back what the frame asked for
    // (these listeners run after the editor's own), so a single seek and a sequence agree.
    const reopen = () => {
      if (menus.heading) setHeadingMenu(...menus.heading)
      if (menus.insert) setInsertMenu(...menus.insert)
    }
    wrap.addEventListener('scroll', reopen)
    win.addEventListener('resize', reopen)
  }

  function setDoc(json) {
    const key = JSON.stringify(json)
    if (key !== lastKey) {
      ed.commands.setContent(json, false)
      lastKey = key
    }
  }

  // Loads the story post through the editor's own setContent (the path a real post takes) once, and
  // keeps its JSON: every frame's document is built on it, so the post is never re-parsed per frame.
  async function loadStory(html, footnotes) {
    win.setContent(html, footnotes)
    await settled()
    base = ed.getJSON().content
    lastKey = null
  }

  function baseDoc() {
    return base.slice()
  }

  // The current document as the app would save it, for a change-bar baseline. Serialized the way
  // getContent does, because getContent keeps returning the loaded source after setDoc (setDoc emits
  // no update, so the editor never drops its raw copy).
  function saved() {
    return { html: win.extractFootnotes(win.toWordPressHTML(ed.getHTML())).content, footnotes: win.getFootnotes() }
  }

  // Change bars through the editor's own baseline (the path a real post takes): on with the post as
  // saved before an edit, off with null. The baseline is set again whenever the document was replaced,
  // and the bars are redrawn every frame: the editor redraws them only when its column resizes, and
  // when the inspector closes the column moves without resizing.
  function setChangeBars(baseline) {
    if (baseline) {
      if (barsKey === null || barsKey !== lastKey) {
        win.setChangeBaseline(baseline.html, baseline.footnotes)
        win.setBodyDirty(true)
        barsKey = lastKey
      }
      win._changeBars.redraw()
    } else if (barsKey !== null) {
      win.setBodyDirty(false)
      barsKey = null
    }
  }

  // A position in the nth textblock of top-level child childIndex: start, end, or start + offset.
  function posInTop(childIndex, offset = 'end', nth = 0) {
    const doc = ed.state.doc
    if (childIndex >= doc.childCount) return null
    let start = 0
    for (let i = 0; i < childIndex; i++) start += doc.child(i).nodeSize
    const child = doc.child(childIndex)
    let found = child.isTextblock ? { node: child, pos: start } : null
    let k = 0
    if (!found) child.descendants((node, pos) => {
      if (found) return false
      if (node.isTextblock && k++ === nth) found = { node, pos: start + 1 + pos }
    })
    if (!found) return null
    const size = found.node.content.size
    return found.pos + 1 + (offset === 'end' ? size : Math.min(offset, size))
  }

  function select(pos) {
    if (pos != null && ed.state.selection.from !== pos) ed.commands.setTextSelection(pos)
  }

  function textblocks() {
    const out = []
    ed.state.doc.descendants((node, pos) => {
      if (node.isTextblock) out.push({ node, pos })
    })
    return out
  }

  // Positions inside the i-th textblock: start, end, or start + offset.
  function posIn(i, offset = 'end') {
    const tb = textblocks()[i]
    if (!tb) return null
    if (offset === 'end') return tb.pos + 1 + tb.node.content.size
    return tb.pos + 1 + Math.min(offset, tb.node.content.size)
  }

  function toWrap(rect) {
    const w = wrap.getBoundingClientRect()
    return { x: rect.left - w.left + wrap.scrollLeft, y: rect.top - w.top + wrap.scrollTop }
  }

  function showCaret(pos, visible) {
    if (pos == null || !visible) {
      caretEl.style.display = 'none'
      return
    }
    const c = ed.view.coordsAtPos(pos)
    const p = toWrap({ left: c.left, top: c.top })
    css(caretEl, { display: 'block', left: `${p.x}px`, top: `${p.y}px`, height: `${c.bottom - c.top}px` })
  }

  function lineRects(from, to) {
    const a = ed.view.domAtPos(from)
    const b = ed.view.domAtPos(to)
    const range = doc.createRange()
    range.setStart(a.node, a.offset)
    range.setEnd(b.node, b.offset)
    const lines = new Map()
    for (const r of range.getClientRects()) {
      if (r.width < 1) continue
      const key = Math.round(r.top)
      const line = lines.get(key)
      if (line) {
        line.left = Math.min(line.left, r.left)
        line.right = Math.max(line.right, r.right)
      } else {
        lines.set(key, { left: r.left, right: r.right, top: r.top, bottom: r.bottom })
      }
    }
    return [...lines.values()]
  }

  function showSelection(range) {
    const rects = range && range[1] > range[0] ? lineRects(range[0], range[1]) : []
    while (selEls.length < rects.length) {
      const el = doc.createElement('div')
      el.className = 'video-sel'
      overlay.appendChild(el)
      selEls.push(el)
    }
    selEls.forEach((el, i) => {
      const r = rects[i]
      if (!r) return css(el, { display: 'none' })
      const p = toWrap(r)
      css(el, { display: 'block', left: `${p.x}px`, top: `${p.y - 1}px`, width: `${r.right - r.left}px`, height: `${r.bottom - r.top + 2}px` })
    })
  }

  function setPending(childIndex, opacity) {
    const rule = childIndex == null ? '' : `.ProseMirror > :nth-child(${childIndex + 1}) { opacity: ${opacity.toFixed(3)}; }`
    if (pendingStyle.textContent !== rule) pendingStyle.textContent = rule
  }

  const menus = { heading: null, insert: null }

  function setInsertMenu(open, hoverItem) {
    menus.insert = open ? [open, hoverItem] : null
    if (open) {
      const r = insertButton.getBoundingClientRect()
      css(insertMenu, { left: `${Math.max(r.left, 8)}px`, top: `${r.bottom + 8}px` })
    }
    insertMenu.classList.toggle('visible', open)
    insertButton.setAttribute('aria-expanded', String(open))
    insertMenu.querySelectorAll('.heading-menu-item').forEach(el => {
      el.classList.toggle('active', open && el.dataset.insert === hoverItem)
    })
  }

  function setHeadingMenu(open, level) {
    menus.heading = open ? [open, level] : null
    const menu = doc.getElementById('heading-menu')
    const button = doc.getElementById('heading-button')
    if (open) {
      const r = button.getBoundingClientRect()
      css(menu, { left: `${Math.max(r.left, 8)}px`, top: `${r.bottom + 8}px` })
    }
    menu.classList.toggle('visible', open)
    button.setAttribute('aria-expanded', String(open))
    menu.querySelectorAll('[data-heading-level]').forEach(el => {
      el.classList.toggle('active', Number(el.dataset.headingLevel) === level)
    })
  }

  function setDropOverlay(on) {
    dropOverlay.classList.toggle('active', on)
  }

  function setScroll(y) {
    const max = wrap.scrollHeight - wrap.clientHeight
    const v = Math.round(Math.min(Math.max(y, 0), max))
    if (wrap.scrollTop !== v) wrap.scrollTop = v
  }

  // Window-space point for something inside the editor frame.
  function frameOrigin() {
    let x = 0, y = 0, el = frame
    while (el && el.id !== 'window') {
      x += el.offsetLeft
      y += el.offsetTop
      el = el.offsetParent
    }
    return [x, y]
  }

  function pointOfSelector(selector, ax = 0.5, ay = 0.5) {
    const el = doc.querySelector(selector)
    const r = el.getBoundingClientRect()
    const [ox, oy] = frameOrigin()
    return [ox + r.left + r.width * ax, oy + r.top + r.height * ay]
  }

  function pointOfPos(pos) {
    const c = ed.view.coordsAtPos(pos)
    const [ox, oy] = frameOrigin()
    return [ox + c.left, oy + (c.top + c.bottom) / 2]
  }

  function posAtPoint([x, y]) {
    const [ox, oy] = frameOrigin()
    return ed.view.posAtCoords({ left: x - ox, top: y - oy })?.pos ?? null
  }

  function blockTop(childIndex) {
    const el = ed.view.dom.children[childIndex]
    return el ? toWrap(el.getBoundingClientRect()).y : 0
  }

  function settled() {
    const imgs = [...doc.images].filter(img => !img.complete)
    const decode = imgs.map(img => new Promise(r => { img.onload = img.onerror = r }))
    return Promise.all([...decode, doc.fonts.ready]).then(
      () => new Promise(r => {
        win.requestAnimationFrame(() => win.requestAnimationFrame(r))
        setTimeout(r, 80)
      })
    )
  }

  // Quill's Swift side calls this while the Evaluate inspector is open (the toolbar button shows as active).
  function setEvaluationPanelOpen(open) { win.setEvaluationPanelOpen?.(open) }

  return {
    setEvaluationPanelOpen, init, loadStory, baseDoc, saved, setChangeBars, posInTop, setDoc, select, posIn, showCaret, showSelection, setPending, setHeadingMenu, setInsertMenu, setDropOverlay,
    setScroll, pointOfSelector, pointOfPos, posAtPoint, blockTop, settled,
  }
})()
