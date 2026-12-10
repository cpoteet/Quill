'use strict'

// The showcase story (video/story.js) feeds the intro video, the site's stills, the seeded Studio
// site and the live demo. Every body must load as real blocks and save back untouched, or those
// four show different posts.

const { test, describe, before, after } = require('node:test')
const assert = require('node:assert/strict')
const { JSDOM, VirtualConsole } = require('jsdom')
const fs = require('fs')
const path = require('path')
const nodeCrypto = require('crypto')

const Story = require('../video/story.js')
const { problems, close: closeValidator } = require('./wp-validator.js')

const htmlPath = path.resolve(__dirname, '../Sources/QuillKit/Resources/editor.html')

let editor
let win

before(async () => {
  const vc = new VirtualConsole()
  const logs = []
  vc.on('jsdomError', e => logs.push('JSDOM_ERROR: ' + (e.detail?.stack || e.message || e)))
  const dom = new JSDOM(fs.readFileSync(htmlPath, 'utf8'), {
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

after(() => { if (win) win.close(); closeValidator() })

const lookup = key => {
  const index = Story.media.findIndex(m => m.key === key)
  return { id: 900 + index, src: `https://slowmiles.example/wp-content/uploads/${key}.png` }
}

function bodies() {
  const finished = Story.post.finished()
  return [
    ['the story post, finished', finished],
    ['the story post, opening', Story.post.opening],
    ...[...Story.posts.slice(1), ...Story.pages, ...Story.drafts].map(item => [item.title, item]),
  ].map(([name, b]) => [name, { html: Story.resolve(b.html, lookup), footnotes: b.footnotes || '[]' }])
}

function passthroughCards() {
  let cards = 0
  editor.state.doc.descendants(node => { if (node.type.name === 'gutenbergPassthrough') cards++ })
  return cards
}

describe('every story body', () => {
  test('every story body loads with no passthrough cards', () => {
    for (const [name, { html, footnotes }] of bodies()) {
      win.setContent(html, footnotes)
      assert.equal(passthroughCards(), 0, name)
    }
  })

  test('every story body saves back byte-identically unedited', () => {
    for (const [name, { html, footnotes }] of bodies()) {
      win.setContent(html, footnotes)
      assert.equal(win.getContent(), html, name)
    }
  })

  test("every story body passes WordPress's validator", () => {
    for (const [name, { html }] of bodies()) assert.deepEqual(problems(html), [], name)
  })

  // getContent() returns the loaded bytes until an edit, so also force a save through Tiptap:
  // that is what a demo visitor's edit or a seeded post edited in Quill produces.
  test("every story body still passes WordPress's validator once Quill saves it", () => {
    for (const [name, { html, footnotes }] of bodies()) {
      win.setContent(html, footnotes)
      const saved = win.extractFootnotes(win.toWordPressHTML(editor.getHTML())).content
      assert.deepEqual(problems(saved), [], `${name}\n${saved}`)
    }
  })
})

describe('the story post', () => {
  test('the story post opens with the blocks the spec lists', () => {
    const html = Story.post.opening.html
    const order = ['<!-- wp:image', '<figcaption', '<!-- wp:paragraph', '<!-- wp:pullquote', '<!-- wp:tabs', '<!-- wp:columns', '<!-- wp:table', '<!-- wp:gallery']
    let at = -1
    for (const marker of order) {
      const next = html.indexOf(marker, at + 1)
      assert.ok(next > at, `${marker} missing or out of order`)
      at = next
    }
    assert.deepEqual([...html.matchAll(/<!-- wp:tab-panel \{"label":"([^"]+)"\}/g)].map(m => m[1]), ['Day 1', 'Day 2', 'Day 3'])
    const gallery = html.slice(html.indexOf('<!-- wp:gallery'), html.indexOf('<!-- /wp:gallery'))
    assert.equal((gallery.match(/<!-- wp:image/g) || []).length, 3)
    assert.ok(!html.includes('<!-- wp:accordion'), 'the write beat adds the Accordion')
    // The footnote sits in the prose, but not in the paragraph Shorter rewrites.
    assert.match(html, /<p>[^<]+<sup data-fn="fn-[^"]+" class="fn"><a href="#fn-[^"]+" id="fn-[^"]+-link">/)
  })

  test('the finished post ends with the closing section', () => {
    const { opening, closing } = Story.post
    const delimiter = '<!-- wp:footnotes /-->'
    assert.equal(Story.post.finished().html, opening.html.replace(delimiter, closing.html + '\n\n' + delimiter))
    assert.ok(closing.html.includes(`<h2 class="wp-block-heading">${closing.heading}</h2>`))
    assert.ok(closing.html.includes(`<span class="wp-block-accordion-heading__toggle-title">${closing.accordionHeading}</span>`))
    assert.ok(closing.html.includes(closing.paragraph))
    assert.ok(closing.html.includes(closing.accordionPanel))
  })

  test('shorter targets a paragraph', () => {
    win.setContent(Story.resolve(Story.post.opening.html, lookup), Story.post.opening.footnotes)
    const block = editor.state.doc.child(Story.post.shorterIndex)
    assert.equal(block.type.name, 'paragraph')
    assert.equal(block.textContent, Story.ai.shorter.source)
  })
})

describe('the lists', () => {
  test('the lists match the demo', () => {
    assert.equal(Story.posts.length, 6)
    assert.equal(Story.pages.length, 4)
    assert.equal(Story.drafts.length, 3)
    assert.equal(Story.posts[0], Story.post)
    for (const d of Story.drafts) {
      assert.equal(d.status, 'local', d.title)
      assert.ok(d.edited, d.title)
    }
    assert.equal(Story.pages.filter(p => p.status === 'draft').length, 1)
    assert.ok(Story.drafts.some(d => d.type === 'page'))
  })

  test('no filler copy', () => {
    const all = [Story.post.finished(), ...Story.posts, ...Story.pages, ...Story.drafts]
    for (const item of all) {
      assert.doesNotMatch(item.html, /lorem|ipsum|sample post|placeholder/i)
      if (item.title) assert.doesNotMatch(item.title, /lorem|ipsum|sample|placeholder/i)
    }
  })

  test('every media reference resolves', () => {
    const keys = new Set(Story.media.map(m => m.key))
    for (const [name, { html }] of bodies()) assert.ok(!html.includes('{{media:'), name)
    const raw = [Story.post.finished(), ...Story.posts, ...Story.pages, ...Story.drafts].map(i => i.html).join('\n')
    for (const [, key] of raw.matchAll(/\{\{media:([a-z0-9-]+):(?:id|src)\}\}/g)) assert.ok(keys.has(key), key)
  })
})
