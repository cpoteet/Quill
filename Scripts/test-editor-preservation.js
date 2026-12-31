'use strict'

// Live Tiptap tests for unsupported-block preservation — loads the REAL
// editor.html in jsdom, same approach as test-editor-containers.js, because
// the wrap/unwrap path crosses setContent, the passthrough node's parse rule
// and getContent, none of which the pure editor-transforms.js helpers reach.

const { test, describe, before, beforeEach, after } = require('node:test')
const assert = require('node:assert/strict')
const { JSDOM, VirtualConsole } = require('jsdom')
const fs = require('fs')
const path = require('path')
const nodeCrypto = require('crypto')

const htmlPath = path.resolve(__dirname, '../Sources/QuillKit/Resources/editor.html')

// An empty report is how the editor says a post is clean, so the banner can
// clear itself; the quiet case is no names, not no message.
const reportedNames = posted => posted.flatMap(m => m.names)

let editor
let win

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

  editor = await new Promise((resolve, reject) => {
    let tries = 0
    const t = setInterval(() => {
      if (win._tiptapEditor) { clearInterval(t); resolve(win._tiptapEditor) }
      else if (++tries > 400) { clearInterval(t); reject(new Error('editor never became ready.\n' + logs.join('\n'))) }
    }, 25)
  })
})

after(() => { if (win) win.close() })

describe('the block parser is live in the editor', () => {
  test('window.parseBlocks is callable', () => {
    const blocks = win.parseBlocks('<!-- wp:paragraph --><p>Hi</p><!-- /wp:paragraph -->')
    assert.equal(blocks.filter(b => b.blockName).length, 1)
  })
})

describe('unsupported blocks become passthrough cards', () => {
  const load = src => win.setContent(src)

  test('a wrapped shortcode parses into one gutenbergPassthrough node', () => {
    const src = '<!-- wp:shortcode -->[gallery ids="1,2"]<!-- /wp:shortcode -->'
    load(src)
    const node = editor.state.doc.child(0)
    assert.equal(node.type.name, 'gutenbergPassthrough')
    assert.equal(node.attrs.unsupportedSource, src)
    assert.equal(node.attrs.blockLabel, 'Shortcode')
  })

  test('the card shows the label and a peek at the content', () => {
    load('<!-- wp:shortcode -->[gallery ids="1,2"]<!-- /wp:shortcode -->')
    const card = win.document.querySelector('#editor .passthrough-card')
    assert.equal(card.querySelector('.passthrough-card-label').textContent, 'Shortcode')
    assert.match(card.querySelector('.passthrough-card-peek').textContent, /\[gallery ids="1,2"\]/)
  })

  test('the peek is truncated for a long block', () => {
    load('<!-- wp:html --><div>' + 'x'.repeat(400) + '</div><!-- /wp:html -->')
    const peek = win.document.querySelector('#editor .passthrough-card-peek').textContent
    assert.ok(peek.length <= 123, `peek was ${peek.length} chars`)
    assert.match(peek, /…$/)
  })

  test('the peek renders markup as text, never as live DOM', () => {
    load('<!-- wp:html --><div class="promo"><b>Hi</b></div><!-- /wp:html -->')
    const peek = win.document.querySelector('#editor .passthrough-card-peek')
    assert.equal(peek.querySelector('b'), null)
    assert.match(peek.textContent, /<b>Hi<\/b>/)
  })

  test('the card points to Code View', () => {
    load('<!-- wp:calendar /-->')
    const hint = win.document.querySelector('#editor .passthrough-card-hint').textContent
    assert.equal(hint, 'Edit in Code View (</>)')
  })

  test('an ordinary unmodeled block with no text renders a labelled card without a preview', () => {
    const src = '<!-- wp:spacer --><div class="wp-block-spacer" style="height:8px"></div><!-- /wp:spacer -->'
    win.setContent(src)
    const card = win.document.querySelector('#editor .passthrough-card')
    assert.equal(card.querySelector('.passthrough-card-label').textContent, 'Spacer')
    assert.equal(card.querySelector('.passthrough-card-peek'), null)
    assert.equal(win.getContent(), src)
  })

  // The class rule is what is left of the old path: a block nested inside a
  // modeled container has no top-level slice to wrap.
  test('an unmodeled block nested in a modeled container still matches by class', () => {
    const src = '<!-- wp:columns -->\n<div class="wp-block-columns"><!-- wp:column -->\n<div class="wp-block-column"><!-- wp:spacer -->\n<div class="wp-block-spacer" style="height:8px"></div>\n<!-- /wp:spacer --></div>\n<!-- /wp:column --></div>\n<!-- /wp:columns -->'
    win.setContent(src)
    assert.equal(win.document.querySelectorAll('#editor .passthrough-card').length, 1)
    assert.equal(win.getContent(), src)
  })
})

describe('styled HTML outside any block becomes a Custom HTML block', () => {
  const DIV = '<div class="ai-disclosure-box">\n  <p>Portions of this post were written with the help of AI.</p>\n</div>'
  const SRC = '<!-- wp:paragraph -->\n<p class="wp-block-paragraph">Overall.</p>\n<!-- /wp:paragraph -->\n\n' + DIV

  test('it loads as a Custom HTML card', () => {
    win.setContent(SRC)
    const card = win.document.querySelector('#editor .passthrough-card')
    assert.equal(card.querySelector('.passthrough-card-label').textContent, 'Custom HTML')
  })

  test('an edit elsewhere saves it as a wp:html block, styling intact', () => {
    win.setContent(SRC)
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    assert.match(win.getContent(), new RegExp('<!-- wp:html -->\\n' + DIV + '\\n<!-- /wp:html -->'))
  })

  test('a bare wrapper still saves its paragraphs as paragraph blocks', () => {
    win.setContent('<div><p>One.</p><p>Two.</p></div>')
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    assert.equal((win.getContent().match(/<!-- wp:paragraph -->/g) || []).length, 2)
  })

  test('an unedited post still round-trips byte-identically', () => {
    win.setContent(SRC)
    assert.equal(win.getContent(), SRC)
  })
})

describe('a wrapper split into start and end cards never saves half of itself', () => {
  const para = t => `<!-- wp:paragraph -->\n<p>${t}</p>\n<!-- /wp:paragraph -->`
  const SRC = '<div class="theme-box">\n' + para('Inside') + '\n</div>\n\n' + para('After')
  const cards = () => {
    const found = []
    editor.state.doc.forEach((node, offset) => {
      if (node.attrs.unsupportedSource) found.push({ node, offset, source: node.attrs.unsupportedSource })
    })
    return found
  }
  const remove = card => editor.view.dispatch(editor.state.tr.delete(card.offset, card.offset + card.node.nodeSize))
  const wrapperTags = html => (html.match(/<\/?div\b[^>]*>/g) || []).filter(t => !/wp-block|data-/.test(t))

  test('it loads as a start card and an end card around the paragraph', () => {
    win.setContent(SRC)
    assert.deepEqual(cards().map(c => c.source), ['<div class="theme-box">', '</div>'])
  })

  test('both cards kept still save the wrapper around the paragraph', () => {
    win.setContent(SRC)
    editor.commands.setTextSelection(editor.state.doc.content.size - 2)
    editor.commands.insertContent('X')
    const out = win.getContent()
    assert.deepEqual(wrapperTags(out), ['<div class="theme-box">', '</div>'])
    assert.ok(out.indexOf('<div class="theme-box">') < out.indexOf('Inside') && out.indexOf('Inside') < out.indexOf('</div>\n'))
  })

  test('deleting the end card drops the start card too, so no unclosed <div> is saved', () => {
    win.setContent(SRC)
    remove(cards()[1])
    const out = win.getContent()
    assert.deepEqual(wrapperTags(out), [])
    assert.match(out, /<p>Inside<\/p>/)
    assert.match(out, /<p>After<\/p>/)
  })

  test('deleting the start card drops the end card too, so no stray </div> is saved', () => {
    win.setContent(SRC)
    remove(cards()[0])
    assert.deepEqual(wrapperTags(win.getContent()), [])
  })

  test('moving the end card above the start card drops both', () => {
    win.setContent(SRC)
    const end = cards()[1]
    const node = end.node
    remove(end)
    editor.view.dispatch(editor.state.tr.insert(0, node))
    assert.deepEqual(cards().map(c => c.source), ['</div>', '<div class="theme-box">'])
    assert.deepEqual(wrapperTags(win.getContent()), [])
  })

  test('of two nested wrappers, deleting the inner end card keeps the outer pair', () => {
    const src = '<div class="outer">\n' + para('Lead') + '\n<section class="inner">\n' + para('Inside') +
      '\n</section>\n' + para('Tail') + '\n</div>'
    win.setContent(src)
    assert.deepEqual(cards().map(c => c.source), ['<div class="outer">', '<section class="inner">', '</section>', '</div>'])
    remove(cards()[2])
    const out = win.getContent()
    assert.ok(!/<section|<\/section>/.test(out))
    assert.deepEqual(wrapperTags(out), ['<div class="outer">', '</div>'])
  })

  test('of two nested wrappers, deleting the outer start card keeps the inner pair', () => {
    win.setContent('<div class="outer">\n' + para('Lead') + '\n<section class="inner">\n' + para('Inside') +
      '\n</section>\n' + para('Tail') + '\n</div>')
    remove(cards()[0])
    const out = win.getContent()
    assert.deepEqual(wrapperTags(out), [])
    assert.deepEqual(out.match(/<\/?section\b[^>]*>/g), ['<section class="inner">', '</section>'])
  })
})

describe('Custom HTML insert and edit', () => {
  const posted = []
  const HTML_BLOCK = '<!-- wp:html -->\n<p>a</p>\n<!-- /wp:html -->'
  const insert = (html, replace = false) => win.insertCustomHTML(JSON.stringify({ html, replace }))
  const editSave = () => { editor.commands.setTextSelection(1); editor.commands.insertContent('X'); return win.getContent() }
  const cards = () => {
    const found = []
    editor.state.doc.descendants((node, pos) => { if (node.type.name === 'gutenbergPassthrough') found.push({ node, pos }) })
    return found
  }

  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      customHTML: { postMessage: m => posted.push(m) },
    })
    // Undo scrolls the selection into view, and jsdom gives text no geometry.
    const rect = { top: 0, left: 0, bottom: 0, right: 0, width: 0, height: 0 }
    for (const proto of [win.Text.prototype, win.Range.prototype]) {
      if (proto.getClientRects) continue
      proto.getClientRects = () => Object.assign([rect], { item: () => rect })
      proto.getBoundingClientRect = () => rect
    }
  })
  beforeEach(() => { posted.length = 0 })

  test('inserted from the middle of a paragraph, the card goes after it and leaves its text whole', () => {
    editor.commands.setContent('<p>abc</p>', { emitUpdate: false })
    editor.commands.setTextSelection(2)
    insert('<p>a</p>')
    const doc = editor.state.doc
    assert.equal(doc.child(0).textContent, 'abc')
    assert.equal(doc.child(1).type.name, 'gutenbergPassthrough')
  })

  test('insert adds one Custom HTML card at the selection', () => {
    win.setContent('<p>Intro</p>')
    editor.commands.setTextSelection(6)
    insert('<div class="box">Hi</div>')
    const all = win.document.querySelectorAll('#editor .passthrough-card')
    assert.equal(all.length, 1)
    assert.equal(all[0].querySelector('.passthrough-card-label').textContent, 'Custom HTML')
    assert.match(editSave(), /Intro<\/p>[\s\S]*<!-- wp:html -->\n<div class="box">Hi<\/div>\n<!-- \/wp:html -->/)
  })

  test('editCustomHTML posts the inner HTML', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    win.editCustomHTML(cards()[0].pos)
    assert.equal(posted.length, 1)
    assert.equal(posted[0].html, '<p>a</p>')
  })

  test('a replace changes only that card and keeps its comment attributes', () => {
    const second = '<!-- wp:html {"metadata":{"name":"N"}} -->\n<p>b</p>\n<!-- /wp:html -->'
    win.setContent('<p>Intro</p>' + HTML_BLOCK + second)
    win.editCustomHTML(cards()[1].pos)
    insert('<p>new</p>', true)
    const out = editSave()
    assert.ok(out.includes(HTML_BLOCK))
    assert.ok(out.includes('<!-- wp:html {"metadata":{"name":"N"}} -->\n<p>new</p>\n<!-- /wp:html -->'))
    assert.ok(!out.includes('<p>b</p>'))
  })

  test('saving the editor unchanged leaves the post byte-exact and unedited', () => {
    const source = '<p>Intro</p><!-- wp:html --><b>x</b><!-- /wp:html -->'
    win.setContent(source)
    win.editCustomHTML(cards()[0].pos)
    insert(posted[0].html, true)
    assert.equal(win.getContent(), source)
  })

  test('a replace after the card was deleted changes nothing', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    const { node, pos } = cards()[0]
    win.editCustomHTML(pos)
    editor.commands.deleteRange({ from: pos, to: pos + node.nodeSize })
    const before = editor.getHTML()
    insert('<p>new</p>', true)
    assert.equal(editor.getHTML(), before)
    assert.equal(cards().length, 0)
  })

  test('undo after a replace restores the old HTML in one step', async () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    // Past prosemirror-history's newGroupDelay, or the load and the replace share one undo step.
    await new Promise(r => setTimeout(r, 600))
    win.editCustomHTML(cards()[0].pos)
    insert('<p>new</p>', true)
    editor.commands.undo()
    assert.equal(cards()[0].node.attrs.unsupportedSource, HTML_BLOCK)
  })

  test('editCustomHTML ignores other cards', () => {
    win.setContent('<p>Intro</p><!-- wp:shortcode -->[x]<!-- /wp:shortcode -->')
    win.editCustomHTML(cards()[0].pos)
    assert.equal(posted.length, 0)
  })

  test('inserting inside a column puts the block after the columns', () => {
    win.setContent('<!-- wp:columns -->\n<div class="wp-block-columns"><!-- wp:column -->\n<div class="wp-block-column"><!-- wp:paragraph -->\n<p>In column</p>\n<!-- /wp:paragraph --></div>\n<!-- /wp:column --></div>\n<!-- /wp:columns -->')
    let inColumn = null
    editor.state.doc.descendants((node, pos) => { if (inColumn === null && node.type.name === 'paragraph') inColumn = pos + 2 })
    editor.commands.setTextSelection(inColumn)
    insert('<p>x</p>')
    const doc = editor.state.doc
    assert.equal(cards().length, 1)
    let columnsAt = -1
    doc.forEach((child, _, i) => { if (child.type.name === 'columnsBlock') columnsAt = i })
    assert.equal(doc.child(columnsAt + 1).type.name, 'gutenbergPassthrough')
  })

  test('inserting with a block selected inside a quote puts the block after the quote', () => {
    win.setContent('<!-- wp:quote -->\n<blockquote class="wp-block-quote"><!-- wp:separator -->\n<hr class="wp-block-separator has-alpha-channel-opacity"/>\n<!-- /wp:separator --></blockquote>\n<!-- /wp:quote -->')
    let rule = null
    editor.state.doc.descendants((node, pos) => { if (rule === null && node.type.name === 'horizontalRule') rule = pos })
    editor.commands.setNodeSelection(rule)
    insert('<p>x</p>')
    const doc = editor.state.doc
    assert.equal(cards().length, 1)
    assert.equal(doc.child(0).type.name, 'blockquote')
    assert.equal(doc.child(1).type.name, 'gutenbergPassthrough')
  })

  test('inserting with a top-level block selected puts the card right after it', () => {
    win.setContent('<p>Intro</p><hr><p>End</p>')
    let rule = null
    editor.state.doc.descendants((node, pos) => { if (rule === null && node.type.name === 'horizontalRule') rule = pos })
    editor.commands.setNodeSelection(rule)
    insert('<p>x</p>')
    const names = []
    editor.state.doc.forEach(child => names.push(child.type.name))
    assert.deepEqual(names, ['paragraph', 'horizontalRule', 'gutenbergPassthrough', 'paragraph'])
  })

  test('an insert after an edit was opened adds a card and leaves the edited one alone', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    win.editCustomHTML(cards()[0].pos)
    editor.commands.setTextSelection(6)
    insert('<p>new</p>')
    assert.deepEqual(cards().map(c => c.node.attrs.unsupportedSource), [win.customHTMLSource('<p>new</p>'), HTML_BLOCK])
  })

  test('a replaced card opens with its new HTML the next time', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    win.editCustomHTML(cards()[0].pos)
    insert('<p>new</p>', true)
    win.editCustomHTML(cards()[0].pos)
    assert.deepEqual(posted.map(m => m.html), ['<p>a</p>', '<p>new</p>'])
    assert.equal(win.document.querySelector('#editor .passthrough-card-label').textContent, 'Custom HTML')
  })

  test('a malformed payload changes nothing', () => {
    win.setContent('<p>Intro</p>')
    editor.commands.setTextSelection(6)
    const before = editor.getHTML()
    win.insertCustomHTML('not json')
    win.insertCustomHTML(JSON.stringify({ html: 3, replace: false }))
    assert.equal(editor.getHTML(), before)
  })

  test('inserting in a footnote does nothing', () => {
    const id = 'fn-1'
    win.setContent(`<!-- wp:paragraph -->\n<p>Body<sup data-fn="${id}" class="fn"><a href="#${id}" id="${id}-link">1</a></sup></p>\n<!-- /wp:paragraph -->\n\n<!-- wp:footnotes /-->`,
      JSON.stringify([{ id, content: 'A note.' }]))
    let inNote = null
    editor.state.doc.descendants((node, pos) => { if (inNote === null && node.type.name === 'footnoteItem') inNote = pos + 2 })
    editor.commands.setTextSelection(inNote)
    const before = editor.getHTML()
    insert('<p>x</p>')
    assert.equal(editor.getHTML(), before)
  })

  test('special characters survive the JSON payload', () => {
    const html = '<script>"\\</script>😀\u2028'
    win.setContent('<p>Intro</p>')
    editor.commands.setTextSelection(6)
    insert(html)
    assert.equal(cards()[0].node.attrs.unsupportedSource, win.customHTMLSource(html))
  })

  test('inserted HTML never runs a handler', async () => {
    win.__ran = 0
    win.setContent('<p>Intro</p>')
    editor.commands.setTextSelection(6)
    insert('<img src="x" onerror="window.__ran++">')
    editSave()
    await new Promise(r => setTimeout(r, 50))
    assert.equal(win.__ran, 0)
  })

  const hint = () => win.document.querySelector('#editor .passthrough-card-hint')

  test('a Custom HTML card offers Edit…', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    assert.ok(hint().textContent.startsWith('Renders as Custom HTML in WordPress · '))
    const button = hint().querySelector('button')
    assert.equal(button.textContent, 'Edit…')
    button.dispatchEvent(new win.MouseEvent('click', { bubbles: true, detail: 1 }))
    assert.equal(posted.length, 1)
    assert.equal(posted[0].html, '<p>a</p>')
  })

  test('double-clicking Edit… opens the editor once', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    const button = hint().querySelector('button')
    for (const [type, detail] of [['click', 1], ['click', 2], ['dblclick', 2]]) {
      button.dispatchEvent(new win.MouseEvent(type, { bubbles: true, detail }))
    }
    assert.equal(posted.length, 1)
  })

  test('double-clicking a Custom HTML card opens the editor', () => {
    win.setContent('<p>Intro</p>' + HTML_BLOCK)
    win.document.querySelector('#editor .passthrough-card').dispatchEvent(new win.MouseEvent('dblclick', { bubbles: true }))
    assert.equal(posted.length, 1)
  })

  test('other cards keep the Code View hint', () => {
    win.setContent('<p>Intro</p><!-- wp:calendar /-->')
    assert.equal(hint().textContent, 'Edit in Code View (</>)')
    assert.equal(hint().querySelector('button'), null)
  })

  test('the insert menu offers Custom HTML', () => {
    const item = win.document.querySelector('#insert-menu [data-insert="customHTML"]')
    assert.equal(item.textContent, 'Custom HTML')
    assert.equal(item.previousElementSibling.dataset.insert, 'preformatted')
    item.dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
    assert.equal(posted.length, 1)
    assert.equal(posted[0].html, undefined)
  })
})

describe('the wrap applies at post_content entry points only', () => {
  const SHORTCODE = '<!-- wp:shortcode -->[gallery ids="1,2"]<!-- /wp:shortcode -->'

  test('setContent wraps, so an edit elsewhere cannot destroy the block', () => {
    win.setContent('<p>Intro</p>' + SHORTCODE)
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    assert.match(win.getContent(), /<!-- wp:shortcode -->\[gallery ids="1,2"\]<!-- \/wp:shortcode -->/)
  })

  // A self-closing block has no element for the class-based card, so inside an open
  // container it vanished on load; the container now loads as one locked card instead.
  test('a container holding a self-closing dynamic block survives an edit elsewhere', () => {
    const src = fs.readFileSync(path.resolve(__dirname, 'fixtures/settings-columns-dynamic.html'), 'utf8')
    win.setContent(src)
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    const saved = win.getContent()
    for (const block of ['<!-- wp:archives {"showPostCounts":true} /-->', '<!-- wp:categories {"showPostCounts":true} /-->', '<!-- wp:latest-comments /-->']) {
      assert.ok(saved.includes(block), block)
    }
  })

  test('an unedited post still round-trips byte-identically', () => {
    const src = '<p>Intro</p>' + SHORTCODE
    win.setContent(src)
    assert.equal(win.getContent(), src)
  })

  test('code view shows the real source, not the wrapper', () => {
    win.setContent(SHORTCODE)
    win.document.getElementById('btn-code-view').dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
    const shown = win.document.getElementById('code-editor').value
    assert.match(shown, /\[gallery ids="1,2"\]/)
    assert.doesNotMatch(shown, /quill-unsupported/)
    win.document.getElementById('btn-code-view').dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
  })

  test('a block hand-edited in code view is re-wrapped on exit', () => {
    win.setContent(SHORTCODE)
    win.document.getElementById('btn-code-view').dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
    const ta = win.document.getElementById('code-editor')
    ta.value = '<!-- wp:shortcode -->[gallery ids="9,9"]<!-- /wp:shortcode -->'
    ta.dispatchEvent(new win.Event('input', { bubbles: true }))
    win.document.getElementById('btn-code-view').dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
    assert.equal(editor.state.doc.child(0).type.name, 'gutenbergPassthrough')
    editor.commands.setTextSelection(1)
    assert.match(win.getContent(), /\[gallery ids="9,9"\]/)
  })

  test('the AI reject path does not double-wrap', () => {
    win.setContent(SHORTCODE)
    const internal = editor.getHTML()
    editor.commands.setContent(internal, { emitUpdate: false })
    assert.equal(editor.state.doc.child(0).type.name, 'gutenbergPassthrough')
    assert.equal((editor.getHTML().match(/wp-block-quill-unsupported/g) || []).length, 1)
  })
})

describe('the unsupported-block corpus survives an edit', () => {
  const src = fs.readFileSync(path.resolve(__dirname, 'fixtures/unsupported-blocks.html'), 'utf8')
  const editSomewhereElse = () => {
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
  }

  test('round-trips byte-identically with no edit', () => {
    win.setContent(src)
    assert.equal(win.getContent(), src)
  })

  test('every unsupported block survives an edit elsewhere', () => {
    win.setContent(src)
    editSomewhereElse()
    const out = win.getContent()
    for (const marker of [
      'wp:html', 'wp:shortcode', 'wp:calendar', 'wp:navigation',
      'wp:block {"ref":1234}', 'wp:nextpage', 'wp:more', 'wp:acme/widget',
    ]) {
      assert.ok(out.includes('<!-- ' + marker), `lost ${marker}`)
    }
    assert.match(out, /<div class="promo"><b>Hi<\/b><\/div>/)
    assert.match(out, /\[gallery ids="1284,1285"\]/)
    assert.match(out, /<div class="acme-widget" data-x="1">Widget<\/div>/)
  })

  test('the edit itself lands in the prose', () => {
    win.setContent(src)
    editSomewhereElse()
    assert.match(win.getContent(), /<p>OXpening prose\.<\/p>/)
  })

  // The markers above are substrings, so a delimiter that came back respaced,
  // with its attributes reordered, or in the wrong place still passes them.
  // The fixture is written with single newlines between blocks and Quill now
  // writes core's blank line, so that one difference is normalised away and
  // every other byte has to match.
  test('every block comes back byte-for-byte, in order, but for the edit', () => {
    const collapse = html => html.replace(/\n{2,}/g, '\n').replace(/\n$/, '')
    win.setContent(src)
    editSomewhereElse()
    assert.equal(collapse(win.getContent()),
      collapse(src).replace('<p>Opening prose.</p>', '<p>OXpening prose.</p>'))
  })

  test('and the blocks are separated the way core separates them', () => {
    win.setContent(src)
    editSomewhereElse()
    const out = win.getContent()
    assert.equal((out.match(/-->\n\n<!-- wp:/g) || []).length, 9, 'one blank line per gap')
    assert.doesNotMatch(out, /\n\n\n/)
  })

  test('saving twice is idempotent', () => {
    win.setContent(src)
    editSomewhereElse()
    const once = win.getContent()
    win.setContent(once)
    assert.equal(win.getContent(), once)
  })

  test('no wrapper markup reaches the saved output', () => {
    win.setContent(src)
    editSomewhereElse()
    assert.doesNotMatch(win.getContent(), /quill-unsupported/)
  })

  test('each unsupported block renders its own card', () => {
    win.setContent(src)
    const labels = Array.from(win.document.querySelectorAll('#editor .passthrough-card-label'))
      .map(el => el.textContent)
    assert.equal(labels.length, 8)
  })
})

describe('the alarm reports only genuine loss', () => {
  const posted = []
  const corpus = () => fs.readFileSync(path.resolve(__dirname, 'fixtures/unsupported-blocks.html'), 'utf8')

  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      blocksAtRisk: { postMessage: m => posted.push(m) },
    })
  })

  test('the transform helpers the editor needs are on window', () => {
    for (const name of ['blockSourceSlices', 'wrapUnsupportedBlocks', 'unrepresentedBlockNames', 'shortBlockName']) {
      assert.equal(typeof win[name], 'function', `window.${name}`)
    }
  })

  test('a fully preserved post posts nothing', () => {
    posted.length = 0
    win.setContent(corpus())
    assert.deepEqual(reportedNames(posted), [])
  })

  test('an ordinary post posts nothing', () => {
    posted.length = 0
    win.setContent('<!-- wp:paragraph --><p>A</p><!-- /wp:paragraph -->')
    assert.deepEqual(reportedNames(posted), [])
  })

  test('every real fixture posts nothing', () => {
    const dir = path.resolve(__dirname, 'fixtures')
    for (const name of fs.readdirSync(dir).filter(f => f.endsWith('.html'))) {
      posted.length = 0
      win.setContent(fs.readFileSync(path.join(dir, name), 'utf8'))
      assert.deepEqual(reportedNames(posted), [], name)
    }
  })

  test('every real fixture loaded twice in one post posts nothing', () => {
    const dir = path.resolve(__dirname, 'fixtures')
    for (const name of fs.readdirSync(dir).filter(f => f.endsWith('.html'))) {
      const html = fs.readFileSync(path.join(dir, name), 'utf8')
      posted.length = 0
      win.setContent(html + '\n\n' + html)
      assert.deepEqual(reportedNames(posted), [], name)
    }
  })

  // The check must not share the wrap's assumptions, or it goes green in
  // exactly the case it exists to catch.
  test('a post whose block the wrap missed is reported', () => {
    const real = win.wrapUnsupportedBlocks
    win.wrapUnsupportedBlocks = html => html
    try {
      posted.length = 0
      win.setContent(corpus())
    } finally {
      win.wrapUnsupportedBlocks = real
    }
    assert.equal(posted.length, 1)
    assert.deepEqual(Array.from(posted[0].names).sort(), ['acme/widget', 'block', 'calendar', 'html', 'more', 'navigation', 'nextpage', 'shortcode'])
  })

  // Counting names rather than instances let a second copy of a block go
  // missing silently, because the surviving one accounted for the name.
  test('one of two blocks with the same name going missing is reported', () => {
    const two = '<!-- wp:html -->\n<div class="a">one</div>\n<!-- /wp:html -->\n\n<!-- wp:html -->\n<div class="b">two</div>\n<!-- /wp:html -->'
    const real = win.wrapUnsupportedBlocks
    win.wrapUnsupportedBlocks = (html, ...rest) => real(html.slice(html.indexOf('\n\n') + 2), ...rest)
    try {
      posted.length = 0
      win.setContent(two)
    } finally {
      win.wrapUnsupportedBlocks = real
    }
    assert.equal(posted.length, 1)
    assert.deepEqual(Array.from(posted[0].names), ['html'])
  })

  test('a second gallery in the same post is not reported', () => {
    const gallery = fs.readFileSync(path.resolve(__dirname, 'fixtures/gallery-block.html'), 'utf8')
    posted.length = 0
    win.setContent(gallery + '\n\n' + gallery)
    assert.deepEqual(reportedNames(posted), [])
  })

  test('a block nested inside a modeled container is counted too', () => {
    const real = win.wrapUnsupportedBlocks
    const src = '<!-- wp:quote -->\n<blockquote class="wp-block-quote"><!-- wp:heading -->\n<h4 class="wp-block-heading">H</h4>\n<!-- /wp:heading --></blockquote>\n<!-- /wp:quote -->'
    posted.length = 0
    win.setContent(src)
    assert.deepEqual(reportedNames(posted), [], 'a nested block that survives is not reported')
    win.wrapUnsupportedBlocks = real
  })

  test('a code-view edit that loses a block is reported', () => {
    const toggle = () => win.document.getElementById('btn-code-view')
      .dispatchEvent(new win.MouseEvent('click', { bubbles: true }))
    win.setContent('<!-- wp:paragraph -->\n<p>A</p>\n<!-- /wp:paragraph -->')
    toggle()
    win.document.getElementById('code-editor').value =
      '<!-- wp:html -->\n<div class="x">y</div>\n<!-- /wp:html -->'
    const real = win.wrapUnsupportedBlocks
    win.wrapUnsupportedBlocks = html => html
    try {
      posted.length = 0
      toggle()
    } finally {
      win.wrapUnsupportedBlocks = real
    }
    assert.equal(posted.length, 1)
    assert.deepEqual(Array.from(posted[0].names), ['html'])
  })

  test('the tripwire goes quiet again once the wrap is restored', () => {
    posted.length = 0
    win.setContent(corpus())
    assert.deepEqual(reportedNames(posted), [])
  })
})

// Banner state 4: after a save that removed a block, reopening the post must
// be quiet — the block is gone from the content, so nothing is missing.
describe('reopening a post that already lost a block is quiet', () => {
  const posted = []
  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      blocksAtRisk: { postMessage: m => posted.push(m) },
    })
  })

  test('content saved with the wrap disabled reloads with no alarm', () => {
    const src = fs.readFileSync(path.resolve(__dirname, 'fixtures/unsupported-blocks.html'), 'utf8')
    const real = win.wrapUnsupportedBlocks
    win.wrapUnsupportedBlocks = html => html
    let squashed
    try {
      win.setContent(src)
      editor.commands.setTextSelection(2)
      editor.commands.insertContent('X')
      squashed = win.getContent()
    } finally {
      win.wrapUnsupportedBlocks = real
    }
    assert.doesNotMatch(squashed, /wp:calendar/)
    posted.length = 0
    win.setContent(squashed)
    assert.deepEqual(reportedNames(posted), [])
  })
})

// A modeled block name is not a guarantee a node can hold it: a self-closing
// separator saves no markup, so it used to be dropped on the first edit and
// the alarm caught it. It is now wrapped like any other unsupported block.
describe('a modeled block that saves no markup is preserved, not reported', () => {
  const posted = []
  const SRC = '<p>Intro</p><!-- wp:separator /-->'

  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      blocksAtRisk: { postMessage: m => posted.push(m) },
    })
  })

  test('it raises no alarm on load', () => {
    posted.length = 0
    win.setContent(SRC)
    assert.deepEqual(reportedNames(posted), [])
  })

  test('it survives an edit elsewhere', () => {
    win.setContent(SRC)
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    const out = win.getContent()
    assert.match(out, /<!-- wp:separator \/-->/)
    assert.doesNotMatch(out, /quill-unsupported/)
  })

  test('a separator WordPress actually wrote stays an editable rule', () => {
    win.setContent('<!-- wp:separator --><hr class="wp-block-separator has-alpha-channel-opacity"/><!-- /wp:separator -->')
    assert.equal(editor.state.doc.child(0).type.name, 'horizontalRule')
  })
})

// Harness-only: verified not to reproduce in the app, where loading a post
// leaves no NodeSelection on the atom. Kept so these suites can drive the real
// window.setContent instead of each one prefixing a reset of its own.
describe('loading an image post after an atom-only post', () => {
  const IMG = '<!-- wp:image {"id":9} -->\n<figure class="wp-block-image"><img src="https://x.test/a.jpg" alt="" class="wp-image-9"/></figure>\n<!-- /wp:image -->'
  const firstType = () => editor.state.doc.child(0).type.name

  test('an image loads after a gallery-only post', () => {
    win.setContent(fs.readFileSync(path.resolve(__dirname, 'fixtures/gallery-block.html'), 'utf8'))
    win.setContent(IMG)
    assert.equal(firstType(), 'image')
  })

  test('an image loads after an embed-only post', () => {
    win.setContent(fs.readFileSync(path.resolve(__dirname, 'fixtures/settings-embed.html'), 'utf8'))
    win.setContent(IMG)
    assert.equal(firstType(), 'image')
  })

  test('the gallery-only post itself still loads', () => {
    win.setContent(IMG)
    win.setContent(fs.readFileSync(path.resolve(__dirname, 'fixtures/gallery-block.html'), 'utf8'))
    assert.equal(firstType(), 'galleryBlock')
  })
})

// The carried-attribute mechanism replays a loaded element's attributes onto
// the live contenteditable, so post content must not be able to smuggle script
// into the WKWebView. Only the real editor can show this — the pure helpers
// never build a DOM.
describe('an attribute that could run script is not carried', () => {
  const liveHTML = () => win.document.querySelector('.ProseMirror').innerHTML

  test('a block-level event handler is dropped', () => {
    win.setContent('<!-- wp:paragraph -->\n<p onmouseover="window.__x=1" data-keep="y">hi</p>\n<!-- /wp:paragraph -->')
    assert.ok(!liveHTML().includes('onmouseover'))
    assert.ok(liveHTML().includes('data-keep="y"'), 'an ordinary attribute is still carried')
  })

  test('an inline mark event handler is dropped', () => {
    win.setContent('<!-- wp:paragraph -->\n<p>a <mark onmouseover="window.__x=1" title="t">b</mark></p>\n<!-- /wp:paragraph -->')
    assert.ok(!liveHTML().includes('onmouseover'))
    assert.ok(liveHTML().includes('title="t"'))
  })

  test('a link event handler is dropped but its other attributes are kept', () => {
    win.setContent('<!-- wp:paragraph -->\n<p><a href="http://x/" onclick="window.__x=1" title="t">c</a></p>\n<!-- /wp:paragraph -->')
    assert.ok(!liveHTML().includes('onclick'))
    assert.ok(liveHTML().includes('title="t"'))
  })

  test('a javascript: URL is dropped from a carried attribute', () => {
    win.setContent('<!-- wp:quote -->\n<blockquote class="wp-block-quote" cite="javascript:alert(1)"><!-- wp:paragraph -->\n<p>q</p>\n<!-- /wp:paragraph --></blockquote>\n<!-- /wp:quote -->')
    assert.ok(!liveHTML().includes('javascript:'))
  })

  test('whitespace inside a scheme does not get it past the filter', () => {
    win.setContent('<!-- wp:quote -->\n<blockquote class="wp-block-quote" cite="java\tscript:alert(1)"><!-- wp:paragraph -->\n<p>q</p>\n<!-- /wp:paragraph --></blockquote>\n<!-- /wp:quote -->')
    assert.ok(!liveHTML().includes('script:'))
  })

  test('an ordinary cite URL is still carried', () => {
    win.setContent('<!-- wp:quote -->\n<blockquote class="wp-block-quote" cite="http://x/"><!-- wp:paragraph -->\n<p>q</p>\n<!-- /wp:paragraph --></blockquote>\n<!-- /wp:quote -->')
    assert.ok(liveHTML().includes('cite="http://x/"'))
  })

  test('a handler never survives an edit back into post_content', () => {
    win.setContent('<!-- wp:paragraph -->\n<p onmouseover="window.__x=1">hi</p>\n<!-- /wp:paragraph -->')
    editor.commands.insertContentAt(editor.state.doc.content.size - 1, '!')
    assert.ok(!win.getContent().includes('onmouseover'))
  })
})

// A fixed sentinel could be typed into a post, and the first-occurrence replace
// then moved the preserved bytes to wherever that text sat.
describe('preserved block bytes cannot be relocated by post text', () => {
  test('text that looks like the old sentinel is left alone', () => {
    const source = '<!-- wp:paragraph -->\n<p>QUILLUNSUPPORTED0QUILLEND</p>\n<!-- /wp:paragraph -->\n\n' +
      '<!-- wp:spacer {"height":"50px"} -->\n' +
      '<div style="height:50px" aria-hidden="true" class="wp-block-spacer"></div>\n' +
      '<!-- /wp:spacer -->\n\n' +
      '<!-- wp:paragraph -->\n<p>tail</p>\n<!-- /wp:paragraph -->'
    win.setContent(source)
    editor.commands.insertContentAt(editor.state.doc.content.size - 1, '!')
    const out = win.getContent()
    assert.ok(out.includes('<p>QUILLUNSUPPORTED0QUILLEND</p>'), 'the literal text stays put')
    assert.ok(out.includes('<!-- wp:spacer {"height":"50px"} -->\n<div style="height:50px" aria-hidden="true" class="wp-block-spacer"></div>\n<!-- /wp:spacer -->'),
      'the spacer keeps its own bytes in its own slot')
    assert.ok(out.indexOf('wp:spacer') > out.indexOf('QUILLUNSUPPORTED0QUILLEND'), 'and its original position')
  })
})

describe('a group with an unsupported block stays locked', () => {
  const posted = []
  const SRC = fs.readFileSync(path.resolve(__dirname, 'fixtures/group-unsupported-children.html'), 'utf8')
  const topLevelSlices = () => Array.from(win.parseBlocks(SRC))
    .filter(b => b.blockName === 'core/group' || b.blockName === 'core/columns')
    .map(b => SRC.slice(b.start, b.end))

  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      blocksAtRisk: { postMessage: m => posted.push(m) },
    })
  })

  test('every top-level group and the columns load as cards holding their exact source', () => {
    win.setContent(SRC)
    const cards = []
    editor.state.doc.forEach(node => { if (node.type.name === 'gutenbergPassthrough') cards.push(node.attrs.unsupportedSource) })
    assert.deepEqual(cards, topLevelSlices())
  })

  test('every slice survives an edit elsewhere byte for byte', () => {
    win.setContent(SRC)
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    const out = win.getContent()
    assert.notEqual(out, SRC)
    for (const slice of topLevelSlices()) assert.ok(out.includes(slice), slice)
  })

  test('the alarm posts nothing', () => {
    posted.length = 0
    win.setContent(SRC)
    assert.deepEqual(reportedNames(posted), [])
  })

  test('a group that opens raises no alarm, on load or after an edit', () => {
    posted.length = 0
    win.setContent(fs.readFileSync(path.resolve(__dirname, 'fixtures/settings-group.html'), 'utf8'))
    editor.commands.setTextSelection(4)
    editor.commands.insertContent('X')
    win.setContent(win.getContent())
    assert.equal(posted.length, 2)
    assert.deepEqual(reportedNames(posted), [])
  })
})

describe('a group with no block comments stays a card', () => {
  const P = '<!-- wp:paragraph -->\n<p>Before.</p>\n<!-- /wp:paragraph -->\n\n'
  const cards = () => { const out = []; editor.state.doc.forEach(n => out.push(n.type.name)); return out }

  for (const [name, group] of [
    ['a video', '<div class="wp-block-group"><p>a</p><video src="a.mp4" controls=""></video></div>'],
    ['an iframe', '<div class="wp-block-group"><p>a</p><iframe src="https://x.test/"></iframe></div>'],
    ['nothing', '<div class="wp-block-group"></div>'],
  ]) {
    test(`one holding ${name} loads as a card and survives an edit elsewhere`, () => {
      win.setContent(P + group)
      assert.ok(!cards().includes('groupBlock'), cards().join(','))
      editor.commands.setTextSelection(2)
      editor.commands.insertContent('X')
      assert.ok(win.getContent().includes(group), win.getContent())
    })
  }
})

// Issue 22.
describe('a list with a bullet Quill cannot open', () => {
  const item = body => `<!-- wp:list-item -->\n<li>${body}</li>\n<!-- /wp:list-item -->`
  const list = (...bodies) => `<!-- wp:list -->\n<ul class="wp-block-list">${bodies.map(item).join('\n\n')}</ul>\n<!-- /wp:list -->`
  const INTRO = '<!-- wp:paragraph -->\n<p>Intro</p>\n<!-- /wp:paragraph -->\n\n'
  const editIntro = src => {
    win.setContent(src)
    editor.view.dispatch(editor.state.tr.insertText('X', 2))
    return win.getContent()
  }
  const blocks = () => { const out = []; editor.state.doc.forEach(n => out.push(n.type.name)); return out }

  for (const [name, body] of Object.entries({
    'a heading': '<h3>Head</h3>text',
    'a quote': '<blockquote><p>q</p></blockquote>',
    'code': '<pre><code>x</code></pre>',
    'an image alone': '<img src="https://example.com/a.png" alt="z"/>',
    'a video': 'text <video src="https://example.com/v.mp4"></video>',
    'an embed frame': '<iframe src="https://example.com"></iframe>',
    'audio': 'text <audio src="https://example.com/a.mp3"></audio>',
    'an object': 'text <object data="https://example.com/x"></object>',
    'a table': '<table><tbody><tr><td>x</td></tr></tbody></table>',
    'a figure': '<figure class="wp-block-image"><img src="https://example.com/a.png" alt="z"/></figure>',
    'a rule': '<hr>',
    'a details': '<details><summary>S</summary><p>d</p></details>',
    'a bold heading': '<strong><h3>Head</h3></strong>',
    'an image whose only text is in a nested list': '<img src="https://example.com/a.png" alt="z"/>' + list('nested text'),
    'a nested bullet with a heading': 'text' + list('<h3>Head</h3>text'),
  })) {
    test(`${name}: an edit elsewhere leaves the list byte for byte`, () => {
      const src = list('a', body, 'c')
      assert.ok(editIntro(INTRO + src).includes(src), win.getContent())
      assert.equal(blocks()[1], 'gutenbergPassthrough')
    })
  }

  test('a list outside any block is kept as Custom HTML', () => {
    const src = '<ul>\n<li>a</li>\n<li><h3>Head</h3>text</li>\n</ul>'
    assert.ok(editIntro('<p>Intro</p>\n' + src).includes(`<!-- wp:html -->\n${src}\n<!-- /wp:html -->`), win.getContent())
  })

  test('a numbered list or a quoted list outside any block is kept as Custom HTML too', () => {
    for (const src of ['<ol>\n<li>a</li>\n<li><h3>Head</h3>text</li>\n</ol>', '<blockquote><ul><li><h3>Head</h3>text</li></ul></blockquote>']) {
      assert.ok(editIntro('<p>Intro</p>\n' + src).includes(`<!-- wp:html -->\n${src}\n<!-- /wp:html -->`), win.getContent())
    }
  })

  test('a quote or group holding such a list stays a card whole', () => {
    const inner = list('<h3>Head</h3>text')
    for (const src of [
      `<!-- wp:quote -->\n<blockquote class="wp-block-quote">${inner}</blockquote>\n<!-- /wp:quote -->`,
      `<!-- wp:group {"layout":{"type":"constrained"}} -->\n<div class="wp-block-group">${inner}</div>\n<!-- /wp:group -->`,
    ]) {
      assert.ok(editIntro(INTRO + src).includes(src), win.getContent())
      assert.equal(blocks()[1], 'gutenbergPassthrough')
    }
  })

  test('a list with no list-item comments is checked too, whatever class it has', () => {
    for (const body of ['<h3>Head</h3>text', 'text <video src="https://example.com/v.mp4"></video>']) {
      const src = `<!-- wp:list -->\n<ul class="wp-block-list"><li>a</li><li>${body}</li></ul>\n<!-- /wp:list -->`
      assert.ok(editIntro(INTRO + src).includes(src), win.getContent())
      assert.equal(blocks()[1], 'gutenbergPassthrough')
    }
  })

  test('a bullet with an image and text stays editable, in either order', () => {
    editIntro(INTRO + list('a', '<img src="https://example.com/a.png" alt="z"/> caption', 'caption <img src="https://example.com/a.png" alt="z"/>'))
    const items = editor.state.doc.child(1)
    assert.equal(items.type.name, 'bulletList')
    const inline = i => Array.from(items.child(i).firstChild.content.content, n => n.type.name)
    assert.deepEqual([inline(1), inline(2)], [['inlineImage', 'text'], ['text', 'inlineImage']])
  })

  test('a bullet that opens with a nested list stays editable and in place', () => {
    const ordered = `<!-- wp:list {"ordered":true} -->\n<ol class="wp-block-list">${item('nested')}</ol>\n<!-- /wp:list -->`
    for (const [nested, type] of [[list('nested'), 'bulletList'], [ordered, 'orderedList']]) {
      const src = list('a', nested, 'c')
      assert.ok(editIntro(INTRO + src).includes(src), win.getContent())
      const outer = editor.state.doc.child(1)
      assert.equal(outer.childCount, 3)
      assert.deepEqual(Array.from(outer.child(1).content.content, n => n.type.name), ['paragraph', type])
    }
  })

  test('a non-breaking space before a nested list is left alone', () => {
    const src = list('a', '&nbsp;' + list('nested'))
    assert.ok(editIntro(INTRO + src).includes(src), win.getContent())
  })

  test('a bullet with text and a video block stays editable', () => {
    editIntro(INTRO + list('<p>text</p><figure class="wp-block-video"><video controls src="https://example.com/v.mp4"></video></figure>'))
    assert.equal(blocks()[1], 'bulletList')
  })

  test('a bullet with text before its heading, or an empty line before code, stays editable', () => {
    editIntro(INTRO + list('text<h3>Head</h3>', '<p></p><pre class="wp-block-code"><code>x</code></pre>'))
    assert.equal(blocks()[1], 'bulletList')
  })
})

describe('a class-only card is separated like any other block', () => {
  const GROUP = '<div class="wp-block-group"><p>Undelimited group.</p><video src="https://example.com/a.mp4" controls=""></video></div>'
  const SRC = '<!-- wp:block {"ref":968} /-->\n\n' + GROUP + '\n\n' +
    '<!-- wp:paragraph -->\n<p>Closing paragraph.</p>\n<!-- /wp:paragraph -->'
  const editClosingParagraph = () => {
    let pos = null
    editor.state.doc.descendants((node, p) => {
      if (pos === null && node.isText && node.text === 'Closing paragraph.') pos = p
    })
    editor.commands.setTextSelection(pos + 1)
    editor.commands.insertContent('X')
  }

  test('an edit elsewhere keeps the blank line on both sides of the card', () => {
    win.setContent(SRC)
    editClosingParagraph()
    assert.equal(win.getContent(), SRC.replace('Closing paragraph.', 'CXlosing paragraph.'))
  })

  test('saving twice is idempotent', () => {
    win.setContent(SRC)
    editClosingParagraph()
    const once = win.getContent()
    win.setContent(once)
    assert.equal(win.getContent(), once)
  })

  test('two class-only cards in a row are separated from each other', () => {
    const P = '<!-- wp:paragraph -->\n<p>Opening.</p>\n<!-- /wp:paragraph -->'
    const src = P + '\n\n' + GROUP + '\n\n' + GROUP
    win.setContent(src)
    editor.commands.setTextSelection(2)
    editor.commands.insertContent('X')
    assert.equal(win.getContent(), src.replace('Opening.', 'OXpening.'))
  })
})

// Pins v2 behaviour for everything Tiptap 3 changes in saved markup
// (docs/superpowers/plans/2026-11-11-tiptap-v3-migration.md, Task 2). Expected values are
// what v2 saves; when v3 differs, v3 is changed, never these.
describe('Tiptap 3 migration: saved markup', () => {
  const editAndSave = src => {
    win.setContent(src)
    let at = null
    editor.state.doc.descendants((n, pos) => { if (at === null && n.isText) at = pos })
    editor.commands.setTextSelection(at)
    editor.commands.insertContent('X')
    return win.getContent()
  }
  const list = ol => `<!-- wp:list {"ordered":true} -->\n${ol}<!-- wp:list-item -->\n<li>x</li>\n<!-- /wp:list-item --></ol>\n<!-- /wp:list -->`

  test('an ordered list styled with list-style-type gains no type attribute', () => {
    const src = '<!-- wp:list {"ordered":true,"type":"lower-alpha"} -->\n<ol style="list-style-type:lower-alpha" class="wp-block-list"><!-- wp:list-item -->\n<li>x</li>\n<!-- /wp:list-item --></ol>\n<!-- /wp:list -->'
    assert.equal(editAndSave(src), src.replace('<li>x</li>', '<li>Xx</li>'))
  })

  test('an ordered list with type="a" keeps it, in the editor and on save', () => {
    const src = list('<ol type="a" class="wp-block-list">')
    win.setContent(src)
    assert.match(editor.getHTML(), /<ol type="a"/)
    assert.equal(editAndSave(src), src.replace('<li>x</li>', '<li>Xx</li>'))
  })

  test('an ordered list with type="1" keeps it on save', () => {
    const src = list('<ol type="1" class="wp-block-list">')
    assert.equal(editAndSave(src), src.replace('<li>x</li>', '<li>Xx</li>'))
  })

  test('table cell align attributes save as authored', () => {
    const src = '<!-- wp:table -->\n<figure class="wp-block-table"><table><tbody><tr><td align="center">c</td><th align="right">h</th></tr></tbody></table></figure>\n<!-- /wp:table -->'
    assert.equal(editAndSave(src), '<!-- wp:table {"hasFixedLayout":false} -->\n<figure class="wp-block-table"><table><tbody><tr><td align="center">Xc</td><th align="right">h</th></tr></tbody></table></figure>\n<!-- /wp:table -->')
  })

  test('a table with a colgroup saves no colwidth on its cells', () => {
    const src = '<!-- wp:table -->\n<figure class="wp-block-table"><table><colgroup><col width="100"><col width="250"></colgroup><tbody><tr><td>a</td><td>b</td></tr></tbody></table></figure>\n<!-- /wp:table -->'
    assert.equal(editAndSave(src), '<!-- wp:table {"hasFixedLayout":false} -->\n<figure class="wp-block-table"><table><tbody><tr><td>Xa</td><td>b</td></tr></tbody></table></figure>\n<!-- /wp:table -->')
  })

  test('a table renders in the editor as a bare table, with no node-view wrapper', () => {
    win.setContent('<!-- wp:table -->\n<figure class="wp-block-table"><table><tbody><tr><td>a</td></tr></tbody></table></figure>\n<!-- /wp:table -->')
    let at = null
    editor.state.doc.descendants((n, pos) => { if (at === null && n.type.name === 'table') at = pos })
    assert.equal(editor.view.nodeDOM(at).tagName, 'TABLE')
  })

  test('a link title saves as authored', () => {
    const src = '<!-- wp:paragraph -->\n<p><a href="https://example.com" title="A title">link</a></p>\n<!-- /wp:paragraph -->'
    assert.equal(editAndSave(src), src.replace('>link<', '>Xlink<'))
  })
})

// The alarm a code-view parse raises belongs to that parse. Undoing it took the lost block out of
// the document but left the banner up, and Swift then held back every later edit from autosave,
// the post-switch flush and quit, over a block that no longer existed.
describe('undoing a code-view parse takes its alarm back', () => {
  const posted = []
  const lossy = '<!-- wp:paragraph -->\n<p>orphan open, never closed\n' +
    '<!-- wp:acme/widget {"x":1} -->\n<div class="acme">custom</div>\n<!-- /wp:acme/widget -->\n'
  const last = () => posted.length ? Array.from(posted.at(-1).names) : null

  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      blocksAtRisk: { postMessage: m => posted.push(m) },
    })
  })

  function parseLossyInCodeView() {
    win.setContent('<!-- wp:paragraph -->\n<p>Start</p>\n<!-- /wp:paragraph -->')
    const button = win.document.getElementById('btn-code-view')
    button.click()
    const area = win.document.getElementById('code-editor')
    area.value = lossy
    area.dispatchEvent(new win.Event('input'))
    button.click()
  }

  test('the lossy parse raises the alarm', () => {
    posted.length = 0
    parseLossyInCodeView()
    assert.deepEqual(last(), ['acme/widget'])
  })

  test('undo clears it, and redo raises it again', () => {
    posted.length = 0
    parseLossyInCodeView()
    editor.commands.undo()
    assert.match(win.getContent(), /<p>Start<\/p>/)
    assert.deepEqual(last(), [])
    editor.commands.redo()
    assert.deepEqual(last(), ['acme/widget'])
  })

  test('an edit after the parse keeps the alarm', () => {
    posted.length = 0
    parseLossyInCodeView()
    editor.commands.insertContentAt(1, 'x')
    assert.deepEqual(last(), ['acme/widget'])
  })

  // A parse that drops a block without changing what is shown leaves two equal documents, so
  // the document cannot say which side of the parse it is on; the alarm stays up, the safe way.
  test('a lossy parse that changes nothing visible keeps its alarm through undo and redo', () => {
    posted.length = 0
    win.setContent('<!-- wp:paragraph -->\n<p>Start</p>\n<!-- /wp:paragraph -->')
    const shown = editor.state.doc
    const button = win.document.getElementById('btn-code-view')
    button.click()
    const area = win.document.getElementById('code-editor')
    area.value = '<!-- wp:paragraph -->\n<p>Start<!-- wp:acme/widget --><span></span><!-- /wp:acme/widget --></p>\n<!-- /wp:paragraph -->'
    area.dispatchEvent(new win.Event('input'))
    button.click()
    assert.ok(editor.state.doc.eq(shown), 'the parse must leave the document as it was for this test to mean anything')
    const raised = last()
    assert.deepEqual(raised, ['acme/widget'])
    editor.commands.undo()
    assert.deepEqual(last(), raised)
    editor.commands.redo()
    assert.deepEqual(last(), raised)
  })

  test('an edit after the parse, undone along with the parse, clears the alarm', () => {
    posted.length = 0
    parseLossyInCodeView()
    // Its own undo step, as typing after a pause is; otherwise history folds it into the parse's.
    editor.chain().command(({ tr }) => { tr.setMeta('closeHistory$', true); return true }).insertContentAt(1, 'x').run()
    editor.commands.undo()
    assert.doesNotMatch(win.getContent(), /<p>Start<\/p>/)
    assert.deepEqual(last(), ['acme/widget'])
    editor.commands.undo()
    assert.match(win.getContent(), /<p>Start<\/p>/)
    assert.deepEqual(last(), [])
  })

  // A second parse with the same alarm recorded nothing and forgot the first, so undoing both
  // left the banner up, and Swift then held back every later edit.
  test('two code-view sessions with the same alarm, both undone, clear it', async () => {
    posted.length = 0
    parseLossyInCodeView()
    // Past history's 500 ms grouping, so the second session is an undo step of its own.
    await new Promise(r => setTimeout(r, 600))
    const button = win.document.getElementById('btn-code-view')
    button.click()
    const area = win.document.getElementById('code-editor')
    area.value = lossy + '<!-- wp:paragraph -->\n<p>more</p>\n<!-- /wp:paragraph -->'
    area.dispatchEvent(new win.Event('input'))
    button.click()
    assert.deepEqual(last(), ['acme/widget'])
    editor.commands.undo()
    assert.doesNotMatch(win.getContent(), /<p>more<\/p>/)
    assert.deepEqual(last(), ['acme/widget'])
    editor.commands.undo()
    assert.equal(win.getContent(), '<!-- wp:paragraph -->\n<p>Start</p>\n<!-- /wp:paragraph -->')
    assert.deepEqual(last(), [])
    editor.commands.redo()
    assert.deepEqual(last(), ['acme/widget'])
  })

  // The first parse, undone, recorded the shown document as clean. The second drops a block
  // without changing that document, so it must speak for it from then on, or typing and undoing
  // the typing matched the old clean record and cleared a loss nothing had undone.
  test('a later parse that changes nothing visible is not cleared by an earlier clean record', () => {
    posted.length = 0
    parseLossyInCodeView()
    editor.commands.undo()
    assert.deepEqual(last(), [])
    const shown = editor.state.doc
    const button = win.document.getElementById('btn-code-view')
    button.click()
    const area = win.document.getElementById('code-editor')
    area.value = '<!-- wp:paragraph -->\n<p>Start<!-- wp:acme/widget --><span></span><!-- /wp:acme/widget --></p>\n<!-- /wp:paragraph -->'
    area.dispatchEvent(new win.Event('input'))
    button.click()
    assert.ok(editor.state.doc.eq(shown), 'the parse must leave the document as it was for this test to mean anything')
    assert.deepEqual(last(), ['acme/widget'])
    editor.chain().command(({ tr }) => { tr.setMeta('closeHistory$', true); return true }).insertContentAt(1, 'x').run()
    editor.commands.undo()
    assert.ok(editor.state.doc.eq(shown))
    assert.deepEqual(last(), ['acme/widget'])
  })

  // The new post's document is the parse's own "after" document, so a step left over from the
  // last post would match it on the undo below and raise that post's alarm here.
  test('a post loaded afterwards is judged on its own', () => {
    posted.length = 0
    parseLossyInCodeView()
    const parsed = editor.state.doc
    const saved = win.getContent()
    win.setContent(saved)
    assert.ok(editor.state.doc.eq(parsed), 'the new post must load as the parse\'s document')
    assert.deepEqual(last(), [])
    editor.commands.insertContentAt(1, 'x')
    editor.commands.undo()
    assert.ok(editor.state.doc.eq(parsed))
    assert.deepEqual(last(), [])
  })
})

// 2026-12-09 #22: a second code-view session showed text made from the squashed document, so the
// lost block was missing from it and the exit read as a repair, cleared the banner, and the next
// save deleted the block. A loss stays raised until the document holds the block again.
describe('a code-view session made from the squashed document keeps the loss raised', () => {
  const posted = []
  const last = () => posted.length ? Array.from(posted.at(-1).names) : null
  const para = t => `<!-- wp:paragraph -->\n<p>${t}</p>\n<!-- /wp:paragraph -->`
  const broken = '<!-- wp:heading -->\n<p>Not a heading</p>\n<!-- /wp:heading -->'
  const healthy = '<!-- wp:heading -->\n<h2 class="wp-block-heading">Real heading</h2>\n<!-- /wp:heading -->'
  const button = () => win.document.getElementById('btn-code-view')
  function codeViewSession(edit) {
    button().click()
    const area = win.document.getElementById('code-editor')
    area.value = edit(area.value)
    area.dispatchEvent(new win.Event('input'))
    button().click()
  }

  before(() => {
    win.webkit = win.webkit || {}
    win.webkit.messageHandlers = Object.assign({}, win.webkit.messageHandlers, {
      blocksAtRisk: { postMessage: m => posted.push(m) },
    })
  })

  test('a second session that adds a paragraph keeps the banner', async () => {
    posted.length = 0
    win.setContent(para('Keep me'))
    codeViewSession(() => [para('Keep me'), broken, para('After')].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    await new Promise(r => setTimeout(r, 600))
    codeViewSession(text => {
      assert.doesNotMatch(text, /wp:heading/, 'the second session shows the squashed document')
      return text + '\n\n' + para('Session two.')
    })
    assert.deepEqual(last(), ['heading'])
  })

  test('a post loaded with the loss keeps it after a visual edit and a code-view edit', () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    editor.commands.insertContentAt(1, 'x')
    codeViewSession(text => text + '\n\n' + para('More'))
    assert.deepEqual(last(), ['heading'])
  })

  test('a healthy heading beside the lost one does not read as the lost one come back', () => {
    posted.length = 0
    win.setContent([healthy, para('Keep me'), broken].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    editor.commands.insertContentAt(1, 'x')
    codeViewSession(text => {
      assert.match(text, /wp:heading/, 'the healthy heading is still in the squashed text')
      return text + '\n\n' + para('More')
    })
    assert.deepEqual(last(), ['heading'])
  })

  test('a healthy heading added after the loss does not read as the lost one come back', () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    editor.chain().setTextSelection(1).insertContentAt(0, { type: 'heading', attrs: { level: 2 }, content: [{ type: 'text', text: 'New' }] }).run()
    codeViewSession(text => text + '\n\n' + para('More'))
    assert.deepEqual(last(), ['heading'])
  })

  test('putting the heading back in a later session clears it', () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken].join('\n\n'))
    editor.commands.insertContentAt(1, 'x')
    codeViewSession(text => text + '\n\n' + '<!-- wp:heading -->\n<h2 class="wp-block-heading">Back</h2>\n<!-- /wp:heading -->')
    assert.deepEqual(last(), [])
  })

  test('deleting the broken block from the real source still clears it', () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    codeViewSession(text => {
      assert.match(text, /wp:heading/, 'an unedited post shows its real source')
      return para('Keep me')
    })
    assert.deepEqual(last(), [])
  })

  test('after Save anyway has saved the loss, a code-view edit no longer carries it', () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken].join('\n\n'))
    editor.commands.insertContentAt(1, 'x')
    win.blockLossSaved()
    codeViewSession(text => text + '\n\n' + para('More'))
    assert.deepEqual(last(), [])
  })

  test('undoing back past the parse that raised it clears it, and the carry with it', async () => {
    posted.length = 0
    win.setContent(para('Start'))
    codeViewSession(() => [para('Start'), broken].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    editor.commands.undo()
    assert.deepEqual(last(), [])
    await new Promise(r => setTimeout(r, 600))
    codeViewSession(text => text + '\n\n' + para('Clean'))
    assert.deepEqual(last(), [], 'an undone loss must not come back on a clean exit')
  })

  // The carry is a count: two lost headings need two back before the loss clears.
  test('with two headings lost, putting one back keeps the loss and the second clears it', async () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken, para('Middle'), broken].join('\n\n'))
    assert.deepEqual(last(), ['heading'])
    editor.commands.insertContentAt(1, 'x')
    const back = t => `<!-- wp:heading -->\n<h2 class="wp-block-heading">${t}</h2>\n<!-- /wp:heading -->`
    codeViewSession(text => text + '\n\n' + back('One back'))
    assert.deepEqual(last(), ['heading'])
    await new Promise(r => setTimeout(r, 600))
    codeViewSession(text => text + '\n\n' + back('Two back'))
    assert.deepEqual(last(), [])
  })

  // A new, empty post reports nothing on load, so the last post's carry must not survive into it.
  test('a loss carried in one post does not follow into an empty post loaded after it', () => {
    posted.length = 0
    win.setContent([para('Keep me'), broken].join('\n\n'))
    editor.commands.insertContentAt(1, 'x')
    assert.deepEqual(last(), ['heading'])
    win.setContent('')
    codeViewSession(text => text + '\n\n' + para('Fresh'))
    assert.deepEqual(last(), [])
  })

  test('the names keep their order across sessions', async () => {
    posted.length = 0
    win.setContent(para('Keep me'))
    codeViewSession(() => [broken, para('a'), '<!-- wp:list -->\n<p>not a list</p>\n<!-- /wp:list -->'].join('\n\n'))
    const first = last()
    assert.equal(first.length, 2)
    await new Promise(r => setTimeout(r, 600))
    codeViewSession(text => '<!-- wp:list -->\n<p>still not</p>\n<!-- /wp:list -->\n\n' + text)
    assert.deepEqual(last(), first)
  })
})

// 2026-12-09 #23: a tag left open in classic markup typed in code view spread into every later block.
describe('an unclosed tag typed in code view stays in its own classic run', () => {
  const P = t => `<!-- wp:paragraph -->\n<p>${t}</p>\n<!-- /wp:paragraph -->`
  for (const [label, classic, tag] of [['italic', '<p>Open <em>italic never closed</p>', 'em'], ['bold', '<p>Unclosed <strong>bold paragraph', 'strong']]) {
    test(`${label}: the block after it is saved plain`, () => {
      win.setContent(P('Start'))
      const button = win.document.getElementById('btn-code-view')
      button.click()
      const area = win.document.getElementById('code-editor')
      area.value = classic + '\n\n' + P('Separate block.') + '\n\n' + P('Closing.')
      area.dispatchEvent(new win.Event('input'))
      button.click()
      const out = win.getContent()
      assert.match(out, /<p>Separate block\.<\/p>/, out)
      assert.match(out, /<p>Closing\.<\/p>/, out)
      assert.match(out, new RegExp(`<${tag}>`), out)
    })
  }
})
