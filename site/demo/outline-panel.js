// The live demo's Outline pane: OutlinePanel.swift rebuilt in HTML over the real editor's outline bridge
// (outlineChanged and outlineCurrent in, moveFromOutline, deleteFromOutline and revealTopLevel out). Every
// drop, key and menu target comes from OutlineModel (outline-model.js), the port of OutlineGeometry.
//
// In, as the app has them: the rows (glyph, label), the current-row bar, the selection, click to reveal,
// ↑/↓, Return to go to a block, drag to reorder (⌘, or Ctrl on other systems, carries a heading's
// section), Delete/Backspace, the right-click menu, and the code-view message. Out: undo/redo from the
// pane, the ⌘ section tint, VoiceOver's custom actions and the announcements.
//
// A classic script: demo.js reads `OutlinePanel` by bare identifier; Node requires it for glyphShapes.

const OutlinePanel = (() => {
  // The editor grip's glyphs (blockGlyphSVG in block-grip.js), so a row's marker is the one beside its
  // block in the editor. Copied verbatim; Scripts/test-live-demo-outline.js fails if the two differ.
  const glyphShapes = {
    image: '<rect x="1" y="2.5" width="12" height="9" rx="1.5"/><path d="M1.5 10.5l3.5-3.5 2.5 2.5 2-2 3 3"/>',
    gallery: '<rect x="4" y="1" width="9" height="8" rx="1.3"/><path d="M4 4H2.3A1.3 1.3 0 0 0 1 5.3v6.4A1.3 1.3 0 0 0 2.3 13h6.4a1.3 1.3 0 0 0 1.3-1.3V9"/>',
    embed: '<rect x="1" y="2.5" width="12" height="9" rx="1.5"/><path d="M5.8 5.2v3.6L8.8 7z" fill="currentColor"/>',
    table: '<rect x="1" y="1.5" width="12" height="11" rx="1.3"/><path d="M5 1.5v11M9 1.5v11M1 5.2h12M1 8.8h12"/>',
    columns: '<rect x="1" y="1.5" width="5.2" height="11" rx="1.2"/><rect x="7.8" y="1.5" width="5.2" height="11" rx="1.2"/>',
    group: '<path d="M3.5 1.5h-2v11h2M10.5 1.5h2v11h-2"/><rect x="4.5" y="4.5" width="5" height="5" rx="0.8"/>',
    buttons: '<rect x="1" y="4" width="12" height="6" rx="2"/><path d="M4.5 7h5"/>',
    chevron: '<path d="M5 3.5L8.5 7 5 10.5"/>',
    accordion: '<path d="M1.5 2.5l1.5 1.5-1.5 1.5M5.5 4h7M1.5 8.5l1.5 1.5-1.5 1.5M5.5 10h7"/>',
    tabs: '<rect x="1" y="4.5" width="12" height="8" rx="1.2"/><path d="M1.6 4.5V2.8a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1v1.7"/>',
    synced: '<path d="M2.6 6a4.5 4.5 0 0 1 8-2.4M11.4 8a4.5 4.5 0 0 1-8 2.4"/><path d="M10.9 1.3v2.6H8.3M3.1 12.7v-2.6h2.6"/>',
    html: '<path d="M5 3.5L1.8 7 5 10.5M9 3.5L12.2 7 9 10.5"/>',
    quote: '<path d="M2 2v10M5.5 4.5h6.5M5.5 7h6.5M5.5 9.5h4"/>',
    block: '<rect x="1.5" y="1.5" width="11" height="11" rx="2" stroke-dasharray="2.2 1.8"/>',
    shortcode: '<path d="M4.5 1.5H2v11h2.5M9.5 1.5H12v11H9.5M8.3 4L5.7 10"/>',
    plugin: '<path d="M5 1.5v3M9 1.5v3M3 4.5h8v2.5a4 4 0 0 1-8 0zM7 11v1.8"/>',
  }

  const CODE_VIEW_MESSAGE = "The outline isn't available in code view."

  function glyphSVG(value) {
    return '<svg width="13" height="13" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.3" '
      + `stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${glyphShapes[value] || glyphShapes.html}</svg>`
  }

  // How the grip sets a text marker (OutlinePanel.textMarkerStyle): ¶, •, ”, a heading level or pre, or the rest.
  function textMarkerClass(value) {
    if (value === '¶') return 'ol-mark-pilcrow'
    if (value === '•') return 'ol-mark-bullet'
    if (value === '”') return 'ol-mark-pullquote'
    if (value === '{}') return 'ol-mark-braces'
    if (value === 'pre' || /^h\d$/.test(value)) return 'ol-mark-caps'
    return 'ol-mark-plain'
  }

  const escape = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c])

  // What VoiceOver reads (OutlinePanel.accessibilityText), as one label.
  function accessibleName(row) {
    if (row.level !== null) return `${row.title || 'Empty heading'}, Heading ${row.level}`
    return row.title ? `${row.marker.label}, ${row.title}` : row.marker.label
  }

  function create(root, editorWin, { onFocusEditor }) {
    const host = root.closest('#window') || document.body
    root.innerHTML = `
      <div class="ol-head">Outline</div>
      <div class="ol-body">
        <div class="ol-list" role="listbox" tabindex="0" aria-label="Outline"></div>
        <div class="ol-empty"></div>
        <div class="ol-drop" aria-hidden="true"></div>
      </div>
      <div class="ol-foot"></div>`
    const list = root.querySelector('.ol-list')
    const empty = root.querySelector('.ol-empty')
    const dropLine = root.querySelector('.ol-drop')
    const foot = root.querySelector('.ol-foot')
    const menu = document.createElement('div')
    menu.className = 'menu ol-menu'
    menu.setAttribute('role', 'menu')
    host.appendChild(menu)

    let open = false
    let snapshot = null
    let rows = []
    let current = -1
    let selection = null

    const selectedRow = () => rows.find(r => r.id === selection) || null
    const focused = () => document.activeElement === list

    function render() {
      const codeView = !!snapshot?.codeView
      list.hidden = !snapshot || codeView
      empty.textContent = codeView ? CODE_VIEW_MESSAGE : ''
      foot.textContent = !snapshot || codeView ? ' ' : rows.length === 1 ? '1 Block' : `${rows.length} Blocks`
      root.classList.toggle('ol-focused', focused())
      list.setAttribute('aria-activedescendant', selection !== null ? `ol-row-${selection}` : '')
      list.innerHTML = rows.map(row => {
        const selected = row.id === selection
        // The bar beside the caret's row, except on the selected row (OutlinePanel.showsCurrentBar).
        const bar = row.topIndex === current && !selected
        const mark = row.marker.kind === 'text'
          ? `<span class="ol-mark ol-text ${textMarkerClass(row.marker.value)}">${escape(row.marker.value)}</span>`
          : `<span class="ol-mark ol-glyph">${glyphSVG(row.marker.value)}</span>`
        return `<div class="ol-row${selected ? ' selected' : ''}${bar ? ' current' : ''}" id="ol-row-${row.id}" role="option"
          aria-selected="${selected}" aria-label="${escape(accessibleName(row))}" data-id="${row.id}">${mark}<span class="ol-label${row.level !== null ? ' heading' : ''}">${escape(OutlineModel.rowLabel(row))}</span></div>`
      }).join('')
    }

    function reveal(row, focusEditor) {
      if (snapshot?.codeView) return
      editorWin.revealTopLevel(row.topIndex, focusEditor)
      if (focusEditor) onFocusEditor()
    }

    function select(row) {
      selection = row ? row.id : null
      render()
      list.querySelector('.ol-row.selected')?.scrollIntoView({ block: 'nearest' })
    }

    function move(target) {
      if (!target) return
      // A false return (a stale rev, a refused range) changes nothing here: the editor posts the list again.
      editorWin.moveFromOutline(target.rev, target.from, target.to, target.gap)
    }

    function remove(target) {
      if (!target) return
      editorWin.deleteFromOutline(target.rev, target.from, target.to)
    }

    // The editor's outline, posted on load and after every edit.
    function onChanged(message) {
      const previous = rows
      rows = OutlineModel.rows(message, previous)
      if (message.removed) selection = OutlineModel.selectionAfterRemoval(selection, previous, rows, message.removed)
      else if (!rows.some(r => r.id === selection)) selection = null
      snapshot = message
      render()
    }

    // The caret's block. A selection left on another block once the list has lost focus goes
    // (OutlinePanel.caretMoveClearsSelection).
    function onCurrent(index) {
      current = index
      const row = selectedRow()
      if (row && !focused() && index >= 0 && row.topIndex !== index) selection = null
      render()
    }

    function setOpen(next) {
      if (next === open) return
      open = next
      editorWin.setOutlineActive(open)
      if (!open) {
        snapshot = null
        rows = []
        selection = null
        current = -1
        closeMenu()
        render()
      }
    }

    // Clicks, keys and the menu.

    list.addEventListener('focus', () => {
      // Keyboard focus arriving in the list starts from the caret's row (selectCurrentRowIfNone).
      if (selection === null && rows.length) selection = (rows.find(r => r.topIndex === current) || rows[0]).id
      render()
    })
    list.addEventListener('blur', () => {
      const row = selectedRow()
      if (row && current >= 0 && row.topIndex !== current) selection = null
      render()
    })

    list.addEventListener('keydown', event => {
      if (!rows.length || snapshot?.codeView) return
      const row = selectedRow()
      const at = row ? rows.indexOf(row) : -1
      if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
        event.preventDefault()
        const next = rows[Math.max(0, Math.min(rows.length - 1, at + (event.key === 'ArrowDown' ? 1 : -1)))]
        select(next)
        reveal(next, false)
      } else if (event.key === 'Enter' && row) {
        event.preventDefault()
        reveal(row, true)
      } else if ((event.key === 'Delete' || event.key === 'Backspace') && row) {
        event.preventDefault()
        remove(OutlineModel.deleteTarget(row, snapshot))
      } else if (event.key === 'Escape') {
        event.preventDefault()
        event.stopPropagation()
        onFocusEditor()
      }
    })

    // Drag to reorder. A press that moves more than a few points drags the row; the line shows the gap
    // it would land in, and the drop goes through OutlineModel.dragMove (⌘ or Ctrl: a heading's section).
    let press = null
    function destinationAt(y) {
      const els = [...list.querySelectorAll('.ol-row')]
      const i = els.findIndex(el => {
        const r = el.getBoundingClientRect()
        return y < r.top + r.height / 2
      })
      return i < 0 ? els.length : i
    }
    function showDropLine(offset) {
      const els = [...list.querySelectorAll('.ol-row')]
      const body = root.querySelector('.ol-body').getBoundingClientRect()
      const ref = els[offset] ? els[offset].getBoundingClientRect().top : els[els.length - 1].getBoundingClientRect().bottom
      dropLine.style.top = `${ref - body.top - 1}px`
      dropLine.classList.add('shown')
    }
    list.addEventListener('mousedown', event => {
      if (event.button !== 0) return
      const el = event.target.closest('.ol-row')
      if (!el) return
      const row = rows.find(r => r.id === Number(el.dataset.id))
      press = { row, el, x: event.clientX, y: event.clientY, dragging: false }
      list.focus()
      select(row)
      event.preventDefault()
      // A double-click goes to the block and hands focus to the editor. Read from the second press, not a
      // dblclick event: the press redraws the list, so the row it landed on is gone before dblclick.
      if (event.detail >= 2) {
        press = null
        reveal(row, true)
        return
      }
      reveal(row, false)
    })
    document.addEventListener('mousemove', event => {
      if (!press) return
      if (!press.dragging && Math.hypot(event.clientX - press.x, event.clientY - press.y) < 4) return
      press.dragging = true
      press.el.classList.add('dragging')
      showDropLine(destinationAt(event.clientY))
    })
    document.addEventListener('mouseup', event => {
      if (!press) return
      const { row, el, dragging } = press
      press = null
      el.classList.remove('dragging')
      dropLine.classList.remove('shown')
      if (!dragging || !snapshot || snapshot.codeView) return
      move(OutlineModel.dragMove(row, destinationAt(event.clientY), event.metaKey || event.ctrlKey, rows, snapshot))
    })

    // The right-click menu (OutlinePanel.rowMenu).
    function closeMenu() {
      menu.classList.remove('open')
    }
    list.addEventListener('contextmenu', event => {
      event.preventDefault()
      const el = event.target.closest('.ol-row')
      if (!el || !snapshot || snapshot.codeView) return
      const row = rows.find(r => r.id === Number(el.dataset.id))
      const heading = row.level !== null
      const items = [
        ['Go to Block', () => reveal(row, true), true],
        '-',
        ['Move Block Up', () => move(OutlineModel.moveTarget(row, snapshot, true)), !!OutlineModel.moveTarget(row, snapshot, true)],
        ['Move Block Down', () => move(OutlineModel.moveTarget(row, snapshot, false)), !!OutlineModel.moveTarget(row, snapshot, false)],
        ...(heading ? ['-',
          ['Move Section Up', () => move(OutlineModel.sectionMoveTarget(row, snapshot, true)), !!OutlineModel.sectionMoveTarget(row, snapshot, true)],
          ['Move Section Down', () => move(OutlineModel.sectionMoveTarget(row, snapshot, false)), !!OutlineModel.sectionMoveTarget(row, snapshot, false)],
        ] : []),
        '-',
        ['Delete Block', () => remove(OutlineModel.deleteTarget(row, snapshot)), !!OutlineModel.deleteTarget(row, snapshot)],
        ...(heading ? [[OutlineModel.sectionDeleteTitle(row), () => remove(OutlineModel.sectionDeleteTarget(row, snapshot)), !!OutlineModel.sectionDeleteTarget(row, snapshot)]] : []),
      ]
      menu.innerHTML = items.map((item, i) => item === '-' ? '<hr>'
        : `<div class="item${item[2] ? '' : ' disabled'}" role="menuitem" data-i="${i}"${item[2] ? '' : ' aria-disabled="true"'}>${escape(item[0])}</div>`).join('')
      menu._items = items
      select(row)
      const hostRect = host.getBoundingClientRect()
      menu.classList.add('open')
      const x = Math.min(event.clientX - hostRect.left + 2, hostRect.width - menu.offsetWidth - 6)
      const y = Math.min(event.clientY - hostRect.top + 2, hostRect.height - menu.offsetHeight - 6)
      menu.style.left = `${x}px`
      menu.style.top = `${y}px`
    })
    menu.addEventListener('mousedown', event => event.preventDefault())
    menu.addEventListener('click', event => {
      const el = event.target.closest('.item')
      if (!el || el.classList.contains('disabled')) return
      const item = menu._items[Number(el.dataset.i)]
      closeMenu()
      item[1]()
    })

    render()
    return { onChanged, onCurrent, setOpen }
  }

  return { create, glyphShapes, glyphSVG }
})()

if (typeof module !== 'undefined') module.exports = OutlinePanel
