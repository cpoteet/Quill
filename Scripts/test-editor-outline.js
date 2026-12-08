'use strict'

// Loads the real editor.html in jsdom and checks the Outline pane's snapshot and bridge:
// docs/superpowers/specs/2026-12-05-document-outline-design.md, as revised by
// docs/superpowers/specs/2026-12-05-outline-single-view-design.md (one Blocks list).
//
// Snapshots are built in the jsdom window's realm, and node:assert/strict compares
// prototypes, so every compared array is rebuilt in Node with Array.from.

const { test, describe, before, after, afterEach } = require('node:test')
const assert = require('node:assert/strict')
const { JSDOM, VirtualConsole } = require('jsdom')
const fs = require('fs')
const path = require('path')
const nodeCrypto = require('crypto')

const htmlPath = path.resolve(__dirname, '../Sources/QuillKit/Resources/editor.html')

let editor
let win
const sentToSwift = []
const posted = []
const currents = []
// How many snapshots had been posted when each current index was.
const snapshotsBeforeCurrent = []
const histories = []

before(async () => {
  const html = fs.readFileSync(htmlPath, 'utf8')
  const vc = new VirtualConsole()
  const logs = []
  vc.on('jsdomError', e => logs.push('JSDOM_ERROR: ' + (e.detail?.stack || e.message || e)))

  const dom = new JSDOM(html, {
    runScripts: 'dangerously',
    resources: 'usable',
    pretendToBeVisual: true,
    url: 'file://' + htmlPath,
    virtualConsole: vc,
  })
  win = dom.window

  if (!win.crypto) win.crypto = {}
  if (!win.crypto.randomUUID) win.crypto.randomUUID = () => nodeCrypto.randomUUID()
  if (!win.matchMedia) win.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {}, addListener() {}, removeListener() {} })
  if (!win.requestAnimationFrame) win.requestAnimationFrame = cb => setTimeout(cb, 0)
  if (!win.ResizeObserver) win.ResizeObserver = class { observe() {} unobserve() {} disconnect() {} }
  // A dispatch scrolls the selection into view, and jsdom gives text no geometry.
  const rect = { top: 0, left: 0, bottom: 0, right: 0, width: 0, height: 0 }
  for (const proto of [win.Text.prototype, win.Range.prototype]) {
    if (proto.getClientRects) continue
    proto.getClientRects = () => Object.assign([rect], { item: () => rect })
    proto.getBoundingClientRect = () => rect
  }
  win.webkit = { messageHandlers: {
    contentChanged: { postMessage: html => sentToSwift.push(html) },
    outlineChanged: { postMessage: m => posted.push(m) },
    outlineCurrent: { postMessage: i => { currents.push(i); snapshotsBeforeCurrent.push(posted.length) } },
    historyChanged: { postMessage: m => histories.push(m) },
  } }

  editor = await new Promise((resolve, reject) => {
    let tries = 0
    const t = setInterval(() => {
      if (win._tiptapEditor) { clearInterval(t); resolve(win._tiptapEditor) }
      else if (++tries > 400) { clearInterval(t); reject(new Error('editor never became ready.\n' + logs.join('\n'))) }
    }, 25)
  })
})

after(() => { if (win) win.close() })

afterEach(() => {
  win.setOutlineActive?.(false)
  posted.length = 0
  currents.length = 0
  snapshotsBeforeCurrent.length = 0
  histories.length = 0
})

const TRAILING = () => new Set(['table', 'galleryBlock', 'embedBlock', 'gutenbergPassthrough', 'horizontalRule'])
const doc = () => editor.state.doc
const saved = () => win.extractFootnotes(win.toWordPressHTML(editor.getHTML())).content
const wait = ms => new Promise(resolve => setTimeout(resolve, ms))
const lastRev = () => posted.at(-1).rev
// A position inside the top-level block at index, at the end of its first textblock.
const endOfBlock = i => win.topLevelPos(doc(), i) + doc().child(i).nodeSize - 1
const codeView = () => win.document.getElementById('btn-code-view').dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
const types = () => { const out = []; doc().forEach(n => out.push(n.type.name)); return out }

function load(html, footnotes) {
  win.setContent(html, footnotes)
  return doc()
}

const block = (name, inner, attrs) =>
  `<!-- wp:${name}${attrs ? ' ' + attrs : ''} -->\n${inner}\n<!-- /wp:${name} -->`
const P = text => block('paragraph', `<p>${text}</p>`)
const H = (level, text) => block('heading', `<h${level} class="wp-block-heading">${text}</h${level}>`, level === 2 ? '' : `{"level":${level}}`)
const SEP = block('separator', '<hr class="wp-block-separator has-alpha-channel-opacity"/>')
const TABLE = block('table', '<figure class="wp-block-table"><table><tbody><tr><td>a</td><td>b</td></tr></tbody></table></figure>')
const GROUP = inner => block('group', `<div class="wp-block-group">${inner}</div>`)

const ID = 'fn-11111111-2222-4333-8444-555555555555'
const marker = id => `<sup data-fn="${id}" class="fn" id="${id}-link"><a href="#${id}">1</a></sup>`
const FOOTNOTES = '<!-- wp:footnotes /-->'
const META = (...ids) => JSON.stringify(ids.map((id, i) => ({ id, content: `Note ${i + 1}` })))

const ACCORDION = '<div role="group" class="wp-block-accordion">' +
  '<div class="wp-block-accordion-item">' +
  '<h3 class="wp-block-accordion-heading wp-block-heading"><button type="button" class="wp-block-accordion-heading__toggle"><span class="wp-block-accordion-heading__toggle-title">One</span></button></h3>' +
  '<div role="region" class="wp-block-accordion-panel"><p>First</p></div></div>' +
  '</div>'
describe('blocksSnapshot', () => {
  test('blocksSnapshot labels each top-level block with blockMarker and its first line', () => {
    load([P('First line'), H(2, 'Head'), SEP].join('\n\n'))
    const s = win.blocksSnapshot(doc(), TRAILING())
    assert.deepEqual(Array.from(s.blocks, b => [b.index, b.marker.label, b.text, b.level]),
      [[0, 'Paragraph', 'First line', undefined], [1, 'Heading 2', 'Head', 2], [2, 'Separator', '', undefined]])
    assert.deepEqual({ ...s.blocks[1].marker }, { kind: 'text', value: 'h2', label: 'Heading 2' })
  })

  test('blocksSnapshot skips the generated trailing paragraph', () => {
    load([P('A'), TABLE].join('\n\n'))
    assert.deepEqual(types(), ['paragraph', 'table', 'paragraph'])
    const s = win.blocksSnapshot(doc(), TRAILING())
    assert.deepEqual(Array.from(s.blocks, b => b.index), [0, 1])
    assert.equal(s.movableCount, 3)
  })

  test('blocksSnapshot lists an anchored empty paragraph left after a final table by Delete Block (#35)', () => {
    load([P('A'), TABLE, P('text'), block('paragraph', '<p id="keep"></p>', '{"anchor":"keep"}')].join('\n\n'))
    editor.view.dispatch(win.deleteTopLevelBlocks(editor.state, 2, 3, TRAILING()).tr)
    assert.deepEqual(types(), ['paragraph', 'table', 'paragraph'])
    assert.deepEqual(Array.from(win.blocksSnapshot(doc(), TRAILING()).blocks, b => b.index), [0, 1, 2])
    assert.match(saved(), /<!-- wp:paragraph \{"anchor":"keep"\} -->\s*<p id="keep"><\/p>/)
  })

  test('blocksSnapshot leaves out the footnotes list', () => {
    load([P('Body' + marker(ID)), FOOTNOTES].join('\n\n'), META(ID))
    const s = win.blocksSnapshot(doc(), TRAILING())
    assert.deepEqual(Array.from(s.blocks, b => b.index), [0])
    assert.equal(s.movableCount, 1)
  })

  test('blocksSnapshot changes when typing inside a paragraph', () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    const before = JSON.stringify(win.blocksSnapshot(doc(), TRAILING()))
    editor.commands.insertContentAt(doc().child(1).nodeSize + doc().child(0).nodeSize - 1, 'more')
    assert.notEqual(JSON.stringify(win.blocksSnapshot(doc(), TRAILING())), before)
  })

  test('blocksSnapshot gives a heading its sectionEnd, and no other block one', () => {
    load([H(2, 'A'), P('a'), H(3, 'A1'), P('a1'), H(2, 'B'), SEP].join('\n\n'))
    assert.deepEqual(types(), ['heading', 'paragraph', 'heading', 'paragraph', 'heading', 'horizontalRule', 'paragraph'])
    const s = win.blocksSnapshot(doc(), TRAILING())
    // B's section stops before the generated trailing paragraph (index 6), as the grip's does.
    assert.deepEqual(Array.from(s.blocks, b => [b.index, b.sectionEnd]),
      [[0, 4], [1, undefined], [2, 4], [3, undefined], [4, 6], [5, undefined]])
    assert.deepEqual(Array.from(s.blocks).filter(b => 'sectionEnd' in b).map(b => b.index), [0, 2, 4])
  })

  test('blocksSnapshot stops a section before the footnotes list', () => {
    load([H(2, 'A'), P('Body' + marker(ID)), FOOTNOTES].join('\n\n'), META(ID))
    assert.equal(doc().lastChild.type.name, 'footnotesList')
    assert.equal(win.blocksSnapshot(doc(), TRAILING()).blocks[0].sectionEnd, 2)
  })

  test('blocksSnapshot reads a container\'s first line from its first textblock', () => {
    load([GROUP(P('Inside') + '\n\n' + P('Second'))].join('\n\n'))
    assert.deepEqual(Array.from(win.blocksSnapshot(doc(), TRAILING()).blocks, b => [b.marker.label, b.text]), [['Group', 'Inside']])
  })
})

describe('outlineFirstLine', () => {
  test('outlineFirstLine stops at a hard break and cuts at 120 characters', () => {
    load([P('One<br>Two'), P('x'.repeat(200))].join('\n\n'))
    assert.equal(win.outlineFirstLine(doc().child(0)), 'One')
    const long = win.outlineFirstLine(doc().child(1))
    assert.equal(long.length, 120)
    assert.ok(long.endsWith('…'))
    assert.equal(long.slice(0, 119), 'x'.repeat(119))
  })

  test('outlineFirstLine never cuts a surrogate pair in half', () => {
    // An emoji straddling the cut: half of it is not valid UTF-8, and Swift drops the snapshot.
    load(P('x'.repeat(118) + '😀' + 'y'.repeat(20)))
    const cut = win.outlineFirstLine(doc().child(0))
    assert.equal(cut, 'x'.repeat(118) + '…')
    assert.ok(cut.isWellFormed())
  })

  test('outlineFirstLine collapses whitespace and gives "" for a block with no text', () => {
    load([P('  Lots   of\tspace  '), SEP].join('\n\n'))
    assert.equal(win.outlineFirstLine(doc().child(0)), 'Lots of space')
    assert.equal(win.outlineFirstLine(doc().child(1)), '')
  })
})

describe('outlineSectionEnd', () => {
  test('outlineSectionEnd matches sectionEnd except before the generated paragraph', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), SEP].join('\n\n'))
    assert.equal(win.outlineSectionEnd(doc(), 0, TRAILING()), 2)
    assert.equal(win.sectionEnd(doc(), 2), 5)
    assert.equal(win.outlineSectionEnd(doc(), 2, TRAILING()), 4)
    assert.equal(win.outlineSectionEnd(doc(), 1, TRAILING()), 2)
  })
})

describe('bridge', () => {
  test('setOutlineActive posts a snapshot at once', () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive(true)
    assert.equal(posted.length, 1)
    assert.deepEqual(Array.from(posted[0].snapshot.blocks, b => b.text), ['A', 'a'])
    assert.equal(typeof posted[0].rev, 'number')
    assert.equal('moved' in posted[0], false)
  })

  test('setOutlineActive opens only on true', () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive('headings')
    win.setOutlineActive('blocks')
    assert.equal(posted.length, 0)
  })

  test('an edit posts at most once per 250ms, and only when the snapshot changed', async () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive(true)
    for (let i = 0; i < 5; i++) {
      editor.commands.insertContentAt(endOfBlock(0), 'x')
      await wait(20)
    }
    await wait(300)
    assert.equal(posted.length, 2)
    assert.equal(posted[1].snapshot.blocks[0].text, 'Axxxxx')
    // Bold changes the document but not its rows.
    editor.commands.setTextSelection({ from: endOfBlock(1) - 1, to: endOfBlock(1) })
    assert.ok(editor.commands.toggleBold())
    await wait(300)
    assert.equal(posted.length, 2, 'an edit that leaves the rows as they were posts nothing')
  })

  test('nothing is posted while the pane is closed', async () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    editor.commands.insertContentAt(endOfBlock(0), 'x')
    editor.commands.setTextSelection(endOfBlock(1))
    await wait(300)
    assert.equal(posted.length, 0)
    assert.equal(currents.length, 0)
  })

  test('closing the pane cancels a pending post', async () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive(true)
    editor.commands.insertContentAt(endOfBlock(0), 'x')
    win.setOutlineActive(false)
    await wait(300)
    assert.equal(posted.length, 1)
  })

  test('moveFromOutline moves a section exactly as the grip does', () => {
    const html = [H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n')
    load(html)
    editor.view.dispatch(win.moveTopLevelBlocks(editor.state, 2, 4, 0, TRAILING()).tr)
    const expected = saved()
    load(html)
    win.setOutlineActive(true)
    const rev = lastRev()
    assert.equal(win.moveFromOutline(rev, 2, 4, 0), rev + 1)
    assert.equal(saved(), expected)
    assert.deepEqual(Array.from(posted.at(-1).snapshot.blocks, b => b.text), ['B', 'b', 'A', 'a'])
  })

  test('a section move from the Blocks view saves as the grip\'s ⌘-drag does', () => {
    // B is an H2 landing before the H3 at 2: a gap the old Headings rule refused.
    const html = [H(2, 'A'), P('a'), H(3, 'A1'), P('a1'), H(2, 'B'), P('b')].join('\n\n')
    load(html)
    editor.view.dispatch(win.moveTopLevelBlocks(editor.state, 4, 6, 2, TRAILING()).tr)
    const expected = saved()
    load(html)
    win.setOutlineActive(true)
    const b = Array.from(posted.at(-1).snapshot.blocks)[4]
    assert.deepEqual([b.index, b.sectionEnd], [4, 6])
    const rev = lastRev()
    assert.equal(win.moveFromOutline(rev, b.index, b.sectionEnd, 2), rev + 1)
    assert.equal(saved(), expected)
    assert.deepEqual(Array.from(posted.at(-1).snapshot.blocks, b => b.text), ['A', 'a', 'B', 'b', 'A1', 'a1'])
  })

  test('a heading moves alone as a one-block move', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    assert.equal(win.moveFromOutline(lastRev(), 2, 3, 0), lastRev())
    assert.deepEqual(Array.from(posted.at(-1).snapshot.blocks, b => b.text), ['B', 'A', 'a', 'b'])
  })

  test('moveFromOutline refuses an old rev and reposts the snapshot', async () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    const old = lastRev()
    editor.commands.insertContentAt(endOfBlock(0), 'x')
    await wait(300)
    const rev = lastRev()
    assert.equal(rev, old + 1)
    const before = saved()
    const count = posted.length
    assert.equal(win.moveFromOutline(old, 2, 4, 0), false)
    assert.equal(saved(), before)
    assert.equal(posted.length, count + 1)
    assert.equal(lastRev(), rev, 'an unchanged snapshot keeps its rev')
  })

  for (const [shape, from, to] of [['block', 1, 2], ['section', 2, 4]]) {
    test(`moveFromOutline refuses a document changed since the last post (${shape})`, () => {
      load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
      win.setOutlineActive(true)
      const rev = lastRev()
      editor.commands.insertContentAt(endOfBlock(0), 'x')
      const before = saved()
      const count = posted.length
      assert.equal(win.moveFromOutline(rev, from, to, 0), false)
      assert.equal(saved(), before)
      assert.equal(posted.length, count + 1)
      assert.equal(lastRev(), rev + 1)
      assert.equal(Array.from(posted.at(-1).snapshot.blocks)[0].text, 'Ax')
    })

    test(`a stale ${shape} move is refused`, async () => {
      // Geometry built from the old snapshot is sent with that snapshot's rev after a newer one
      // was posted: it fits the new rows too, but it was computed from the old ones.
      load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
      win.setOutlineActive(true)
      const old = lastRev()
      editor.commands.insertContentAt(0, '<p>New intro</p>')
      await wait(300)
      assert.equal(lastRev(), old + 1)
      assert.deepEqual(types(), ['paragraph', 'heading', 'paragraph', 'heading', 'paragraph'])
      const before = saved()
      assert.equal(win.moveFromOutline(old, from + 1, to + 1, 0), false)
      assert.equal(saved(), before)
    })
  }

  test('moveFromOutline refuses a to that is no longer the section end', () => {
    load([H(2, 'A'), P('a'), P('a2'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    const before = saved()
    assert.equal(win.moveFromOutline(lastRev(), 0, 2, 5), false)
    assert.equal(saved(), before)
  })

  test('a range that is neither one block nor a heading\'s section is refused', () => {
    load([P('a'), P('b'), P('c'), H(2, 'D'), P('d'), P('d2')].join('\n\n'))
    win.setOutlineActive(true)
    const before = saved()
    assert.equal(win.moveFromOutline(lastRev(), 0, 2, 3), false, 'two paragraphs')
    assert.equal(win.moveFromOutline(lastRev(), 3, 5, 0), false, 'part of a section')
    assert.equal(win.moveFromOutline(lastRev(), 1, 4, 0), false, 'a range starting at a paragraph')
    assert.equal(saved(), before)
  })

  test('moveFromOutline refuses in code view', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    codeView()
    try {
      assert.equal(win.moveFromOutline(rev, 2, 4, 0), false)
    } finally {
      codeView()
    }
    assert.deepEqual(Array.from(win.blocksSnapshot(doc(), TRAILING()).blocks, b => b.text), ['A', 'a', 'B', 'b'])
  })

  test('moveFromOutline refuses while the pane is closed', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    win.setOutlineActive(false)
    assert.equal(win.moveFromOutline(rev, 2, 4, 0), false)
  })

  test('a successful move returns the new rev and posts at once', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b'), H(2, 'C'), P('c')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    const r = win.moveFromOutline(rev, 4, 6, 2)
    assert.equal(r, rev + 1)
    assert.equal(lastRev(), r)
    assert.equal(win.moveFromOutline(r, 2, 4, 0), r + 1)
    assert.deepEqual(Array.from(win.blocksSnapshot(doc(), TRAILING()).blocks, b => b.text), ['C', 'c', 'A', 'a', 'B', 'b'])
  })

  test('swapping two same-looking sections still bumps rev and carries moved', () => {
    // Both rows read "same": only the text after the hard break tells them apart.
    load([H(2, 'Features'), P('same<br>one'), H(2, 'Features'), P('same<br>two')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    const before = JSON.stringify(posted.at(-1).snapshot)
    assert.equal(win.moveFromOutline(rev, 2, 4, 0), rev + 1)
    assert.equal(JSON.stringify(posted.at(-1).snapshot), before)
    assert.equal(lastRev(), rev + 1)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 2, to: 4, newFrom: 0 })
    assert.equal(doc().child(1).textContent, 'sametwo')
  })

  test('a move made in the editor bumps rev and carries moved, even when the snapshot is unchanged', () => {
    // Both read "same": the editor's ⌃⌘↓ swaps them without changing the list.
    load([P('same<br>one'), P('same<br>two'), P('end')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    const before = JSON.stringify(posted.at(-1).snapshot)
    editor.commands.setTextSelection(endOfBlock(0))
    assert.equal(win.moveBlock('down'), true)
    assert.equal(JSON.stringify(posted.at(-1).snapshot), before)
    assert.equal(lastRev(), rev + 1)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 1, newFrom: 1 })
    // A list move computed before the swap is refused, not applied to the other paragraph.
    assert.equal(win.moveFromOutline(rev, 0, 1, 3), false)
    assert.equal(doc().child(0).textContent, 'sametwo')
  })

  test('an editor move inside the throttle posts the pending edit first, so moved describes the list Swift holds', () => {
    load([P('A'), P('B'), P('C')].join('\n\n'))
    win.setOutlineActive(true)
    const before = posted.length
    // An insertion still inside the 250ms throttle, then ⌃⌘↑ on C right away.
    editor.commands.insertContentAt(0, '<p>X</p>')
    editor.commands.setTextSelection(endOfBlock(3))
    assert.equal(win.moveBlock('up'), true)
    assert.equal(posted.length, before + 2)
    const flushed = posted.at(-2)
    assert.equal(flushed.moved, undefined)
    assert.deepEqual(Array.from(flushed.snapshot.blocks, b => b.text), ['X', 'A', 'B', 'C'])
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 3, to: 4, newFrom: 2 })
    assert.equal(posted.at(-1).rev, flushed.rev + 1)
  })

  // The grip's drop is the third move path (_dropGripDrag): it too flushes a throttled edit and
  // posts `moved` at once, or the selected row's ID would follow the wrong block.
  test('a grip drop posts the pending edit first, then the move with moved', () => {
    load([P('A'), P('B'), P('C')].join('\n\n'))
    win.setOutlineActive(true)
    const before = posted.length
    editor.commands.insertContentAt(0, '<p>X</p>')
    const stub = { effectAllowed: 'uninitialized', dropEffect: 'none', clearData() {}, setData() {}, setDragImage() {} }
    win.gripDragStart(editor.view, { dataTransfer: stub }, { from: 0, to: 1 })
    const plugin = editor.state.plugins.find(p => p.key.startsWith('blockMove$'))
    // jsdom lays nothing out, so every gap is at y 0 and the drop lands at the last one.
    assert.equal(plugin.props.handleDrop(editor.view, { clientY: 100, clientX: 0, preventDefault() {} }, null, true), true)
    assert.deepEqual(types(), ['paragraph', 'paragraph', 'paragraph', 'paragraph'])
    assert.deepEqual(Array.from({ length: 4 }, (_, i) => doc().child(i).textContent), ['A', 'B', 'C', 'X'])
    assert.equal(posted.length, before + 2)
    const flushed = posted.at(-2)
    assert.equal(flushed.moved, undefined)
    assert.deepEqual(Array.from(flushed.snapshot.blocks, b => b.text), ['X', 'A', 'B', 'C'])
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 1, newFrom: 3 })
    assert.deepEqual(Array.from(posted.at(-1).snapshot.blocks, b => b.text), ['A', 'B', 'C', 'X'])
    assert.equal(posted.at(-1).rev, flushed.rev + 1)
  })

  test('moveFromOutline refuses the unlisted generated paragraph and indexes outside the post', () => {
    load([P('A'), TABLE].join('\n\n'))
    win.setOutlineActive(true)
    assert.deepEqual(types(), ['paragraph', 'table', 'paragraph'])
    assert.equal(posted.at(-1).snapshot.movableCount, 3)
    const rev = lastRev()
    const before = saved()
    for (const [from, to, gap, why] of [
      [2, 3, 0, 'the generated paragraph after a final table'],
      [0, 1, 4, 'a gap past the end'],
      [-1, 0, 2, 'a negative index'],
      [3, 4, 0, 'a block past the end'],
      [0.5, 1.5, 2, 'not an integer'],
    ]) {
      const count = posted.length
      assert.equal(win.moveFromOutline(rev, from, to, gap), false, why)
      assert.equal(posted.length, count + 1, 'a refusal reposts the list: ' + why)
      assert.deepEqual(types(), ['paragraph', 'table', 'paragraph'], why)
    }
    assert.equal(saved(), before)
    assert.equal(lastRev(), rev, 'nothing changed, so the rev stays')
  })

  // Swift drops below the last row at gap movableCount, past the generated paragraph it does not list.
  test('a drop below the last row lands past a final table and leaves no stray paragraph', () => {
    load([P('A'), TABLE].join('\n\n'))
    win.setOutlineActive(true)
    const s = posted.at(-1).snapshot
    const rev = lastRev()
    assert.equal(win.moveFromOutline(rev, 0, 1, s.movableCount), rev + 1)
    assert.deepEqual(types(), ['table', 'paragraph'])
    assert.equal(doc().child(1).textContent, 'A')
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 1, newFrom: 1 })
    assert.deepEqual(Array.from(posted.at(-1).snapshot.blocks, b => [b.index, b.marker.label, b.text]),
      [[0, 'Table', 'a'], [1, 'Paragraph', 'A']])
  })

  // Swift resets its current row when a post loads, then calls setOutlineActive(true) again on a
  // pane already open: the caret's row must come again even though the editor sent it before.
  test('reopening the feed sends the caret\'s row again, even when it has not changed', () => {
    load([P('Zero'), P('One')].join('\n\n'))
    win.setOutlineActive(true)
    editor.commands.setTextSelection(endOfBlock(1))
    assert.equal(currents.at(-1), 1)
    const count = currents.length
    win.setOutlineActive(true)
    assert.equal(currents.length, count + 1)
    assert.equal(currents.at(-1), 1)
  })

  test('revealTopLevel ignores an index outside the movable blocks, and focusEditor focuses', async () => {
    load([P('Hello'), P('After')].join('\n\n'))
    assert.equal(win.movableCount(doc()), 2)
    editor.commands.setTextSelection(3)
    for (const index of [-1, 2, 1.5, '1']) {
      win.revealTopLevel(index, false)
      assert.equal(editor.state.selection.from, 3, String(index))
    }
    await wait(50)
    editor.view.dom.blur()
    win.revealTopLevel(1, true)
    assert.equal(editor.state.selection.from, win.topLevelPos(doc(), 1) + 1)
    await wait(50) // Tiptap's focus lands on the next frame
    assert.equal(editor.view.hasFocus(), true)
  })

  test('an outline move marks the same blocks moved as the grip', () => {
    const html = [H(2, 'A'), H(2, 'B'), SEP].join('\n\n')
    load(html)
    win.setChangeBaseline(html, '[]')
    win.setBodyDirty(true)
    win.setOutlineActive(true)
    const b = Array.from(posted.at(-1).snapshot.blocks)[1]
    assert.deepEqual([b.index, b.sectionEnd], [1, 3])
    const rev = lastRev()
    assert.equal(win.moveFromOutline(rev, 1, 3, 0), rev + 1)
    assert.deepEqual(types(), ['heading', 'horizontalRule', 'heading'])
    assert.deepEqual([...win._changeMarks().moved], [0, 1])
    win.setBodyDirty(false)
  })

  test('the snapshot after a move carries moved with newFrom as a top-level index', () => {
    load([P('Intro'), H(2, 'A'), P('a'), H(2, 'B'), P('b'), P('b2')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    assert.equal(win.moveFromOutline(rev, 1, 3, 6), rev + 1)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 1, to: 3, newFrom: 4 })
    assert.equal(doc().child(4).textContent, 'A')
  })

  test('setContent while active posts the new post\'s snapshot', () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive(true)
    load([H(2, 'Other'), P('o')].join('\n\n'))
    assert.deepEqual(Array.from(posted.at(-1).snapshot.blocks, b => b.text), ['Other', 'o'])
  })

  test('setContent while active posts even when the new post looks the same', () => {
    load('')
    win.setOutlineActive(true)
    const count = posted.length
    const rev = lastRev()
    const currentCount = currents.length
    load('')
    assert.equal(posted.length, count + 1)
    assert.ok(lastRev() > rev, 'a new post never shares the last post\'s rev')
    // The caret's row comes again for the new post, though its index is the one already sent.
    assert.ok(currents.length > currentCount, 'the current row is sent for the new post')
    assert.equal(currents.at(-1), 0)
  })

  test('scrolling the editor does not move the current row: it marks the caret\'s block', async () => {
    load([P('Zero'), P('One'), P('Two'), P('Three')].join('\n\n'))
    win.setOutlineActive(true)
    const wrap = win.document.getElementById('editor-wrap')
    // Laid out so that a scroll-following rule (the last block above 30% of the view) would
    // pick row 1: the check can fail.
    const tops = [0, 100, 500, 900]
    const stubs = tops.map((top, i) => {
      const dom = editor.view.nodeDOM(win.topLevelPos(doc(), i))
      dom.getBoundingClientRect = () => ({ top, bottom: top + 20, left: 0, right: 0, width: 0, height: 20 })
      return dom
    })
    Object.defineProperty(wrap, 'clientHeight', { configurable: true, get: () => 1000 })
    let scrollTop = 0
    Object.defineProperty(wrap, 'scrollTop', { configurable: true, get: () => scrollTop, set: v => { scrollTop = v } })
    try {
      win.revealTopLevel(2, false)
      assert.equal(currents.at(-1), 2)
      const count = currents.length
      scrollTop = 380  // the author scrolls
      wrap.dispatchEvent(new win.Event('scroll'))
      await wait(50)
      assert.equal(currents.length, count, 'a scroll posts nothing')
      assert.equal(currents.at(-1), 2)
    } finally {
      delete wrap.clientHeight
      delete wrap.scrollTop
      for (const dom of stubs) delete dom.getBoundingClientRect
    }
  })

  test('leaving code view while active posts a snapshot', () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive(true)
    codeView()
    const count = posted.length
    codeView()
    assert.equal(posted.length, count + 1)
    assert.equal(posted.at(-1).codeView, undefined)
  })

  test('entering code view while active posts a snapshot marked codeView', () => {
    load([H(2, 'A'), P('a')].join('\n\n'))
    win.setOutlineActive(true)
    const count = posted.length
    codeView()
    try {
      assert.equal(posted.length, count + 1)
      assert.equal(posted.at(-1).codeView, true)
      // Opening the pane in code view says so from the first snapshot.
      win.setOutlineActive(false)
      win.setOutlineActive(true)
      assert.equal(posted.at(-1).codeView, true)
    } finally {
      codeView()
    }
  })

  test('revealTopLevel does nothing in code view', () => {
    load([P('Hello'), P('After')].join('\n\n'))
    editor.commands.setTextSelection(1)
    codeView()
    try {
      win.revealTopLevel(1, true)
      assert.equal(editor.state.selection.from, 1)
    } finally {
      codeView()
    }
  })

  test('a no-op drop returns the current rev and adds no undo step', () => {
    load([H(2, 'A'), P('a'), P('a2'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    const count = posted.length
    assert.equal(editor.can().undo(), false)
    assert.equal(win.moveFromOutline(rev, 0, 3, 2), rev, 'a section dropped inside itself')
    assert.equal(win.moveFromOutline(rev, 1, 2, 2), rev, 'a block dropped on its own place')
    assert.equal(editor.can().undo(), false)
    assert.equal(posted.length, count)
  })

  test('a move is one undo step', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    const before = saved()
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
    assert.notEqual(saved(), before)
    editor.commands.undo()
    assert.equal(saved(), before)
  })

  // ⌘Z and Edit → Undo with keyboard focus in the Outline list: the list is not in the web
  // view's responder chain, so Swift calls this instead (run log 2026-12-06, issue 1).
  test('undoFromOutline undoes and redoes a move without focusing the editor', async () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    const before = saved()
    win.setOutlineActive(true)
    await wait(50) // a focus the load scheduled for the next frame
    const view = editor.view
    view.dom.blur()
    const original = view.focus
    let focused = 0
    view.focus = function () { focused++; return original.call(this) }
    try {
      assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
      const moved = saved()
      assert.equal(win.undoFromOutline(false), true)
      assert.equal(saved(), before)
      assert.equal(win.undoFromOutline(true), true)
      assert.equal(saved(), moved)
      await wait(50)
      assert.equal(focused, 0)
      assert.equal(view.hasFocus(), false)
    } finally {
      view.focus = original
    }
  })

  test('undoFromOutline returns false with nothing to undo, and refuses in code view', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    assert.equal(win.undoFromOutline(false), false, 'nothing to undo')
    assert.equal(win.undoFromOutline(true), false, 'nothing to redo')
    assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
    const moved = saved()
    codeView()
    try {
      assert.equal(win.undoFromOutline(false), false)
    } finally {
      codeView()
    }
    assert.equal(saved(), moved)
  })

  test('undoFromOutline still undoes with the find bar open', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    const before = saved()
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
    win.openFindBar()
    try {
      assert.equal(win.undoFromOutline(false), true)
    } finally {
      win.document.getElementById('find-close').click()
    }
    assert.equal(saved(), before)
  })

  test('historyChanged posts whether undo and redo can run, only when that changes', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    assert.deepEqual({ ...histories.at(-1) }, { undo: false, redo: false })
    const count = histories.length
    editor.commands.setTextSelection(endOfBlock(1))
    assert.equal(histories.length, count, 'a selection change alone posts nothing')
    editor.commands.insertContent('x')
    assert.deepEqual({ ...histories.at(-1) }, { undo: true, redo: false })
    const typed = histories.length
    editor.commands.insertContent('y')
    assert.equal(histories.length, typed, 'more typing posts nothing')
    editor.commands.undo()
    assert.deepEqual({ ...histories.at(-1) }, { undo: false, redo: true })
  })

  test('moveFromOutline leaves the editor unfocused', async () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    await wait(50) // a focus the load scheduled for the next frame
    const view = editor.view
    view.dom.blur()
    assert.equal(view.hasFocus(), false)
    const original = view.focus
    let focused = 0
    view.focus = function () { focused++; return original.call(this) }
    try {
      assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
      await wait(50)
      assert.equal(focused, 0)
      assert.equal(view.hasFocus(), false)
      // The check can fail: the grip's own path, from the same unfocused editor, focuses it.
      editor.commands.setTextSelection(endOfBlock(0))
      assert.equal(win.moveBlock('down'), true)
      await wait(50)
      assert.ok(focused > 0)
      assert.equal(view.hasFocus(), true)
    } finally {
      view.focus = original
    }
  })

  test('revealTopLevel puts the caret at the block start, node-selects an atom', () => {
    load([P('Hello'), SEP, P('After')].join('\n\n'))
    win.revealTopLevel(2, false)
    assert.equal(editor.state.selection.from, win.firstTextblockPos(doc(), win.topLevelPos(doc(), 2)))
    assert.equal(editor.state.selection.empty, true)
    win.revealTopLevel(1, false)
    assert.equal(editor.state.selection.node?.type.name, 'horizontalRule')
  })

  test('reveal scrolls with the editor unfocused', () => {
    load([P('One'), P('Two'), H(2, 'Three'), P('Four')].join('\n\n'))
    const proto = win.Element.prototype
    const original = proto.scrollIntoView
    const scrolled = []
    proto.scrollIntoView = function () { scrolled.push(this) }
    try {
      win.revealTopLevel(1, false)
      assert.equal(scrolled.at(-1), editor.view.nodeDOM(win.topLevelPos(doc(), 1)))
      win.revealTopLevel(2, false)
      assert.equal(scrolled.at(-1), editor.view.nodeDOM(win.topLevelPos(doc(), 2)))
    } finally {
      proto.scrollIntoView = original
    }
  })

  test('the Headings-only editor API is gone', () => {
    for (const name of ['headingsSnapshot', 'revealHeading', 'outlineHeadingPos', 'outlineSectionMayLandAt', '_outlineEachHeading']) {
      assert.equal(typeof win[name], 'undefined', name)
    }
  })

  test('handing focus to the editor restores the selection it held, not where WebKit puts the caret', () => {
    load([P('Intro'), H(2, 'A'), P('a')].join('\n\n'))
    win.revealTopLevel(2, false)
    const revealed = editor.state.selection.from
    win.outlineHoldSelection()
    // WebKit's own focus restore lands the caret somewhere else first.
    editor.commands.setTextSelection(1)
    win.outlineFocusEditor()
    assert.equal(editor.state.selection.from, revealed)
  })

  test('a held selection is dropped once the document changes', () => {
    load([P('Intro'), H(2, 'A'), P('a')].join('\n\n'))
    win.revealTopLevel(2, false)
    win.outlineHoldSelection()
    editor.commands.insertContentAt(1, 'z')
    editor.commands.setTextSelection(3)
    win.outlineFocusEditor()
    assert.equal(editor.state.selection.from, 3)
  })

  test('outlineCurrent marks the caret\'s block', () => {
    load([P('Intro'), H(2, 'A'), P('a'), H(3, 'A1'), P('a1'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    editor.commands.setTextSelection(endOfBlock(6))
    assert.equal(currents.at(-1), 6)
    editor.commands.setTextSelection(endOfBlock(3))
    assert.equal(currents.at(-1), 3)
    editor.commands.setTextSelection(endOfBlock(0))
    assert.equal(currents.at(-1), 0)
    const count = currents.length
    editor.commands.setTextSelection(endOfBlock(0) - 1)
    assert.equal(currents.length, count, 'posted only when it changes')
  })

  test('an index into an edited document waits for the post with its rows', async () => {
    load([P('Intro'), P('Second')].join('\n\n'))
    win.setOutlineActive(true)
    editor.commands.setTextSelection(win.topLevelPos(doc(), 1) + 1)
    assert.equal(currents.at(-1), 1)
    // Return at the paragraph's start: an empty paragraph goes above, the caret stays in "Second".
    editor.commands.splitBlock()
    assert.equal(currents.at(-1), 1, 'not paired with the rows Swift still holds')
    await wait(300)
    assert.equal(currents.at(-1), 2)
    assert.equal(posted.at(-1).snapshot.blocks.length, 3)
    assert.equal(snapshotsBeforeCurrent.at(-1), posted.length, 'sent after the post with its rows')
  })

  test('outlineCurrent marks a container\'s row for a caret inside it', () => {
    load([H(2, 'A'), P('a'), ACCORDION].join('\n\n'))
    win.setOutlineActive(true)
    editor.commands.setTextSelection(win.topLevelPos(doc(), 2) + 3)
    assert.equal(editor.state.selection.$from.parent.type.name, 'accordionHeading')
    assert.equal(currents.at(-1), 2)
  })
})

// Delete Block and Delete Section from the pane's right-click menu, and ⌫ on a selected row.
describe('deleteFromOutline', () => {
  const ID2 = 'fn-66666666-7777-4888-8999-aaaaaaaaaaaa'
  const texts = () => Array.from(posted.at(-1).snapshot.blocks, b => b.text)
  const caretIndex = () => win.topLevelIndexAt(doc(), editor.state.selection.from)

  test('a heading deleted alone leaves its section\'s body to the section above', () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b'), H(3, 'B1'), P('b1'), H(2, 'C')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    assert.equal(win.deleteFromOutline(rev, 2, 3), rev + 1)
    assert.deepEqual(texts(), ['A', 'a', 'b', 'B1', 'b1', 'C'])
    assert.deepEqual({ ...posted.at(-1).removed }, { from: 2, to: 3 })
  })

  test('a section delete takes its subsections and stops at the next heading of its level', () => {
    const html = [H(2, 'A'), P('a'), H(2, 'B'), P('b'), H(3, 'B1'), P('b1'), H(2, 'C'), P('c')].join('\n\n')
    load(html)
    editor.view.dispatch(editor.state.tr.delete(win.topLevelPos(doc(), 2), win.topLevelPos(doc(), 6)))
    const expected = saved()
    load(html)
    win.setOutlineActive(true)
    const b = Array.from(posted.at(-1).snapshot.blocks)[2]
    assert.deepEqual([b.index, b.sectionEnd], [2, 6])
    assert.equal(win.deleteFromOutline(lastRev(), b.index, b.sectionEnd), lastRev())
    assert.equal(saved(), expected)
    assert.deepEqual(texts(), ['A', 'a', 'C', 'c'])
    assert.deepEqual({ ...posted.at(-1).removed }, { from: 2, to: 6 })
  })

  test('the caret goes to the block that took the deleted one\'s place, without focusing the editor', () => {
    load([P('a'), P('b'), P('c')].join('\n\n'))
    win.setOutlineActive(true)
    editor.view.dom.blur()
    assert.notEqual(win.document.activeElement, editor.view.dom)
    assert.ok(win.deleteFromOutline(lastRev(), 1, 2))
    assert.equal(caretIndex(), 1)
    assert.equal(doc().child(1).textContent, 'c')
    assert.equal(currents.at(-1), 1)
    assert.deepEqual({ ...posted.at(-1).removed }, { from: 1, to: 2 })
    assert.equal(snapshotsBeforeCurrent.at(-1), posted.length, 'the new index follows the post with its rows')
    assert.notEqual(win.document.activeElement, editor.view.dom)
  })

  test('deleting the last block puts the caret in the block above', () => {
    load([P('a'), P('b'), P('c')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 2, 3))
    assert.equal(caretIndex(), 1)
    assert.deepEqual(texts(), ['a', 'b'])
  })

  test('deleting the only block leaves one empty paragraph', () => {
    load(P('only'))
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 0, 1))
    assert.deepEqual(types(), ['paragraph'])
    assert.equal(doc().textContent, '')
    assert.equal(posted.at(-1).snapshot.blocks.length, 1)
  })

  test('deleting a whole post\'s only section above its footnotes leaves one empty paragraph and no notes', () => {
    load([H(2, 'A'), P('a' + marker(ID)), FOOTNOTES].join('\n\n'), META(ID))
    win.setOutlineActive(true)
    const b = Array.from(posted.at(-1).snapshot.blocks)[0]
    assert.deepEqual([b.index, b.sectionEnd], [0, 2])
    assert.ok(win.deleteFromOutline(lastRev(), 0, 2))
    assert.deepEqual(types(), ['paragraph'])
    win.flushContent()
    assert.deepEqual(JSON.parse(win.getFootnotes()), [])
  })

  test('a deleted block\'s footnote goes with it, and one undo brings both back', () => {
    load([P('First' + marker(ID)), P('Second' + marker(ID2)), FOOTNOTES].join('\n\n'), META(ID, ID2))
    const before = doc().toJSON()
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 0, 1))
    win.flushContent()
    assert.deepEqual(JSON.parse(win.getFootnotes()).map(n => n.id), [ID2])
    editor.commands.undo()
    assert.deepEqual(doc().toJSON(), before)
    win.flushContent()
    assert.deepEqual(JSON.parse(win.getFootnotes()).map(n => n.id), [ID, ID2])
  })

  test('a delete straight after typing is its own undo step', () => {
    load([P('A'), P('B')].join('\n\n'))
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('x')
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 1, 2))
    editor.commands.undo()
    assert.deepEqual(Array.from({ length: doc().childCount }, (_, i) => doc().child(i).textContent), ['Ax', 'B'])
  })

  test('deleting a final table drops the generated paragraph after it', () => {
    load([P('a'), TABLE].join('\n\n'))
    assert.deepEqual(types(), ['paragraph', 'table', 'paragraph'])
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 1, 2))
    assert.deepEqual(types(), ['paragraph'])
    assert.deepEqual(texts(), ['a'])
  })

  test('deleting a last section that ends in a table drops the generated paragraph', () => {
    load([P('intro'), H(2, 'A'), P('a'), TABLE].join('\n\n'))
    win.setOutlineActive(true)
    const a = Array.from(posted.at(-1).snapshot.blocks)[1]
    assert.deepEqual([a.index, a.sectionEnd], [1, 4], 'the section stops before the generated paragraph')
    assert.ok(win.deleteFromOutline(lastRev(), 1, 4))
    assert.deepEqual(types(), ['paragraph'])
    assert.equal(caretIndex(), 0)
  })

  test('deleting the block between a table and its generated paragraph keeps the paragraph', () => {
    load([TABLE, SEP].join('\n\n'))
    assert.deepEqual(types(), ['table', 'horizontalRule', 'paragraph'])
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 1, 2))
    assert.deepEqual(types(), ['table', 'paragraph'])
    assert.equal(posted.at(-1).snapshot.blocks.length, 1, 'still the unlisted generated paragraph')
    assert.equal(caretIndex(), 0)
  })

  test('deleting the block above a final table leaves the table its paragraph', () => {
    load([P('a'), TABLE].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 0, 1))
    assert.deepEqual(types(), ['table', 'paragraph'])
    assert.equal(caretIndex(), 0)
  })

  test('the generated paragraph itself is refused', () => {
    load([P('a'), TABLE].join('\n\n'))
    win.setOutlineActive(true)
    const before = saved()
    assert.equal(win.deleteFromOutline(lastRev(), 2, 3), false)
    assert.deepEqual(types(), ['paragraph', 'table', 'paragraph'])
    assert.equal(saved(), before)
  })

  test('an old rev, a changed document and a range that is not a block or a section are refused', async () => {
    load([P('a'), P('b'), H(2, 'C'), P('c'), P('c2')].join('\n\n'))
    win.setOutlineActive(true)
    const before = saved()
    const rev = lastRev()
    assert.equal(win.deleteFromOutline(rev, 0, 2), false, 'two paragraphs')
    assert.equal(win.deleteFromOutline(rev, 2, 4), false, 'part of a section')
    assert.equal(win.deleteFromOutline(rev, 1, 4), false, 'a range starting at a paragraph')
    assert.equal(win.deleteFromOutline(rev, 0, 0), false, 'empty')
    assert.equal(win.deleteFromOutline(rev, 4, 6), false, 'past the end')
    assert.equal(win.deleteFromOutline(rev, '0', 1), false, 'not an integer')
    assert.equal(saved(), before)
    editor.commands.insertContentAt(endOfBlock(0), 'x')
    assert.equal(win.deleteFromOutline(rev, 1, 2), false, 'edited inside the throttle')
    await wait(300)
    assert.equal(win.deleteFromOutline(rev, 1, 2), false, 'an older rev')
    assert.equal(doc().childCount, 5)
  })

  test('deleting the post\'s one empty paragraph again changes nothing and adds no undo step', () => {
    load(P('only'))
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 0, 1))
    const rev = lastRev()
    const count = posted.length
    assert.equal(win.deleteFromOutline(rev, 0, 1), rev, 'a no-op returns the current rev')
    assert.equal(posted.length, count)
    editor.commands.undo()
    assert.equal(doc().textContent, 'only', 'the first undo brings the deleted text back')
  })

  test('undoing a pane delete posts the rows it brings back, and redoing it posts the delete', async () => {
    load([H(2, 'A'), P('a'), H(2, 'C'), P('c')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 0, 2))
    assert.equal(win.undoFromOutline(false), true)
    await wait(300)
    assert.deepEqual({ ...posted.at(-1).inserted }, { from: 0, to: 2 })
    assert.deepEqual(texts(), ['A', 'a', 'C', 'c'])
    assert.equal(win.undoFromOutline(true), true)
    await wait(300)
    assert.deepEqual({ ...posted.at(-1).removed }, { from: 0, to: 2 })
    assert.equal(posted.at(-1).inserted, undefined)
    assert.deepEqual(texts(), ['C', 'c'])
  })

  test('undoing a swap of two same-looking blocks posts the reverse move and refuses the pre-undo rev', async () => {
    const IMG = src => block('image', `<figure class="wp-block-image"><img src="${src}" alt=""/></figure>`)
    load([IMG('a.png'), IMG('b.png')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 0, 1, 2))
    const swapped = lastRev()
    const json = JSON.stringify(posted.at(-1).snapshot)
    assert.equal(win.undoFromOutline(false), true)
    await wait(300)
    assert.equal(JSON.stringify(posted.at(-1).snapshot), json, 'the rows read the same')
    assert.equal(lastRev(), swapped + 1)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 1, to: 2, newFrom: 0 })
    assert.equal(win.deleteFromOutline(swapped, 1, 2), false)
    assert.equal(doc().child(1).attrs.src, 'b.png')
  })

  test('deleteFromOutline refuses in code view and while the pane is closed', () => {
    load([P('a'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    const rev = lastRev()
    codeView()
    try {
      assert.equal(win.deleteFromOutline(rev, 0, 1), false)
    } finally {
      codeView()
    }
    win.setOutlineActive(false)
    assert.equal(win.deleteFromOutline(rev, 0, 1), false)
    assert.equal(doc().childCount, 2)
  })
})

// Undo and redo of the pane's own edits, and the checks a move and a delete share.
describe('undo, redo and refusals from the pane', () => {
  const texts = () => Array.from(posted.at(-1).snapshot.blocks, b => b.text)
  const settle = () => wait(300)
  // A keystroke in block i, closed off as its own undo step.
  const typeIn = (i, text) => editor.view.dispatch(editor.state.tr.insertText(text, endOfBlock(i)).setMeta('closeHistory$', true))

  test('redoing a section move posts the move again, and undoing it posts the reverse of all its blocks', async () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 2, to: 4, newFrom: 0 })
    assert.equal(win.undoFromOutline(false), true)
    await settle()
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 2, newFrom: 2 })
    assert.deepEqual(texts(), ['A', 'a', 'B', 'b'])
    const undone = lastRev()
    assert.equal(win.undoFromOutline(true), true)
    await settle()
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 2, to: 4, newFrom: 0 })
    assert.deepEqual(texts(), ['B', 'b', 'A', 'a'])
    assert.equal(lastRev(), undone + 1)
  })

  // Undoing a swap of two same-looking blocks leaves the snapshot as it was, so only the undo's
  // own post (mapping and rev) stops a ⌫ sent straight after it from deleting the other block.
  // Before the flush in undoFromOutline that post waited for the 250 ms throttle, and the delete
  // was accepted against the pre-undo rows.
  test('an undo from the pane posts its mapping at once, so a delete sent straight after it at the old rev is refused', () => {
    load([P('x'), P('x'), P('y')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 1, 2, 0))
    const beforeUndo = lastRev()
    assert.equal(win.undoFromOutline(false), true)
    assert.equal(lastRev(), beforeUndo + 1)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 1, newFrom: 1 })
    assert.ok(!win.deleteFromOutline(beforeUndo, 1, 2))
    assert.deepEqual(texts(), ['x', 'x', 'y'])
    assert.equal(editor.state.doc.childCount, 3)
  })

  // The editor's own move paths record their edit too (_outlineMoved with tr.before), so an undo
  // from the list after ⌃⌘↓ or a grip drop posts the reverse move.
  test('undoing a move made with moveBlock posts the reverse move', async () => {
    load([P('A'), P('B'), P('C')].join('\n\n'))
    win.setOutlineActive(true)
    editor.commands.setTextSelection(endOfBlock(0))
    assert.equal(win.moveBlock('down'), true)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 1, newFrom: 1 })
    assert.equal(win.undoFromOutline(false), true)
    await settle()
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 1, to: 2, newFrom: 0 })
    assert.deepEqual(texts(), ['A', 'B', 'C'])
  })

  test('undoing a grip drop posts the reverse move', async () => {
    load([P('A'), P('B'), P('C')].join('\n\n'))
    win.setOutlineActive(true)
    const stub = { effectAllowed: 'uninitialized', dropEffect: 'none', clearData() {}, setData() {}, setDragImage() {} }
    win.gripDragStart(editor.view, { dataTransfer: stub }, { from: 0, to: 1 })
    const plugin = editor.state.plugins.find(p => p.key.startsWith('blockMove$'))
    // jsdom lays nothing out, so every gap is at y 0 and the drop lands at the last one.
    assert.equal(plugin.props.handleDrop(editor.view, { clientY: 100, clientX: 0, preventDefault() {} }, null, true), true)
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 0, to: 1, newFrom: 2 })
    assert.deepEqual(texts(), ['B', 'C', 'A'])
    assert.equal(win.undoFromOutline(false), true)
    await settle()
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 2, to: 3, newFrom: 0 })
    assert.deepEqual(texts(), ['A', 'B', 'C'])
  })

  test('undoing two pane edits in turn posts each one\'s own mapping, newest first', async () => {
    load([P('a'), P('b'), P('c'), P('d')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 0, 1, 2))
    assert.deepEqual(texts(), ['b', 'a', 'c', 'd'])
    assert.ok(win.deleteFromOutline(lastRev(), 3, 4))
    assert.deepEqual(texts(), ['b', 'a', 'c'])
    assert.equal(win.undoFromOutline(false), true)
    await settle()
    assert.deepEqual({ ...posted.at(-1).inserted }, { from: 3, to: 4 })
    assert.equal(posted.at(-1).moved, undefined)
    assert.deepEqual(texts(), ['b', 'a', 'c', 'd'])
    assert.equal(win.undoFromOutline(false), true)
    await settle()
    assert.deepEqual({ ...posted.at(-1).moved }, { from: 1, to: 2, newFrom: 0 })
    assert.equal(posted.at(-1).inserted, undefined)
    assert.deepEqual(texts(), ['a', 'b', 'c', 'd'])
  })

  test('undoing typing made after a pane delete carries no mapping', async () => {
    load([P('a'), P('b'), P('c')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.deleteFromOutline(lastRev(), 1, 2))
    typeIn(0, 'x')
    await settle()
    assert.deepEqual(texts(), ['ax', 'c'])
    assert.equal(win.undoFromOutline(false), true)
    await settle()
    const last = posted.at(-1)
    assert.deepEqual(texts(), ['a', 'c'])
    assert.deepEqual([last.moved, last.removed, last.inserted], [undefined, undefined, undefined])
  })

  // The early return for an unchanged snapshot must still send a caret index left waiting.
  test('a caret index waiting on an edit the rows do not show is sent once the throttle runs', async () => {
    load([P('one'), P('two')].join('\n\n'))
    win.setOutlineActive(true)
    assert.equal(currents.at(-1), 0)
    const count = posted.length
    const bold = editor.schema.marks.bold.create()
    const tr = editor.state.tr.addMark(1, endOfBlock(0), bold)
    // The caret moves to the second block in the same transaction (TextSelection is the selection's class).
    tr.setSelection(editor.state.selection.constructor.create(tr.doc, endOfBlock(1)))
    editor.view.dispatch(tr)
    assert.equal(win.topLevelIndexAt(doc(), editor.state.selection.from), 1)
    assert.equal(currents.at(-1), 0, 'waits for the post')
    await settle()
    assert.equal(posted.length, count, 'the rows read the same, so no snapshot')
    assert.equal(currents.at(-1), 1)
  })

  test('the editor posts whether it can undo and redo as the pane moves and undoes, with the editor unfocused', async () => {
    load([H(2, 'A'), P('a'), H(2, 'B'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    await wait(50) // a focus the load scheduled for the next frame
    editor.view.dom.blur()
    assert.deepEqual({ ...histories.at(-1) }, { undo: false, redo: false })
    assert.ok(win.moveFromOutline(lastRev(), 2, 4, 0))
    assert.deepEqual({ ...histories.at(-1) }, { undo: true, redo: false })
    assert.equal(win.undoFromOutline(false), true)
    assert.deepEqual({ ...histories.at(-1) }, { undo: false, redo: true })
    assert.equal(win.undoFromOutline(true), true)
    assert.deepEqual({ ...histories.at(-1) }, { undo: true, redo: false })
    assert.equal(editor.view.hasFocus(), false)
  })

  test('deleteFromOutline refuses with the find bar open, where undoFromOutline does not', () => {
    load([P('a'), P('b')].join('\n\n'))
    win.setOutlineActive(true)
    win.openFindBar()
    try {
      assert.equal(win.deleteFromOutline(lastRev(), 0, 1), false)
      assert.equal(doc().childCount, 2)
    } finally {
      win.document.getElementById('find-close').click()
    }
  })

  test('a delete and an undo from the pane are refused while an AI operation is pending', () => {
    load([P('One'), P('Two is long enough')].join('\n\n'))
    win.setOutlineActive(true)
    assert.ok(win.moveFromOutline(lastRev(), 0, 1, 2))
    const moved = saved()
    const from = win.firstTextblockPos(doc(), win.topLevelPos(doc(), 0))
    editor.commands.setTextSelection({ from, to: from + 15 })
    try {
      assert.ok(win.beginAIOperation())
      assert.equal(win.deleteFromOutline(lastRev(), 0, 1), false)
      assert.equal(win.undoFromOutline(false), false)
      assert.equal(saved(), moved)
    } finally {
      load('<p></p>')
    }
  })
})
