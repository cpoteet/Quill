'use strict'

// Loads the real editor.html in jsdom and checks window.flushContent, which Swift
// calls before it saves, previews, switches posts or quits.

const { test, describe, before, after } = require('node:test')
const assert = require('node:assert/strict')
const { JSDOM, VirtualConsole } = require('jsdom')
const fs = require('fs')
const path = require('path')
const nodeCrypto = require('crypto')

const htmlPath = path.resolve(__dirname, '../Sources/QuillKit/Resources/editor.html')

let editor
let win
const sentToSwift = []
const codeViewPosts = []
const historyPosts = []

const wait = ms => new Promise(resolve => setTimeout(resolve, ms))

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
  win.webkit = { messageHandlers: {
    contentChanged: { postMessage: html => sentToSwift.push(html) },
    codeViewChanged: { postMessage: active => codeViewPosts.push(active) },
    historyChanged: { postMessage: m => historyPosts.push({ ...m }) },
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

function typeAtEnd(text) {
  editor.commands.focus('end')
  editor.commands.insertContent(text)
}

describe('flushContent', () => {
  test('returns typing the debounce has not posted yet', () => {
    win.setContent('<p>Start</p>', '')
    typeAtEnd(' typed')
    const snapshot = win.flushContent()
    assert.ok(snapshot, 'expected a snapshot')
    assert.match(snapshot.html, /Start typed/)
    assert.equal(typeof snapshot.footnotes, 'string')
  })

  test('cancels the pending post instead of sending it again', async () => {
    win.setContent('<p>Start</p>', '')
    typeAtEnd(' again')
    const before = sentToSwift.length
    win.flushContent()
    await wait(650)
    assert.equal(sentToSwift.length, before)
  })

  test('returns null when nothing is waiting to be posted', async () => {
    win.setContent('<p>Start</p>', '')
    typeAtEnd(' posted')
    await wait(650)
    assert.equal(win.flushContent(), null)
  })

  test('returns null once setContent has replaced the document', () => {
    win.setContent('<p>Old</p>', '')
    typeAtEnd(' edit')
    win.setContent('<p>New</p>', '')
    assert.equal(win.flushContent(), null)
  })

  test('returns null once syncContentToSwift has posted the typing', () => {
    win.setContent('<p>Start</p>', '')
    typeAtEnd(' synced')
    win.syncContentToSwift()
    assert.equal(win.flushContent(), null)
  })

  test('the snapshot is exactly what the debounce would have posted', () => {
    win.setContent('<!-- wp:paragraph -->\n<p>Start</p>\n<!-- /wp:paragraph -->', '')
    typeAtEnd(' typed')
    const snapshot = win.flushContent()
    win.syncContentToSwift()
    assert.equal(snapshot.html, sentToSwift.at(-1))
  })

  test('the snapshot splits footnotes out: the delimiter in the HTML, the bodies in the meta', () => {
    const id = 'fn-11111111-2222-4333-8444-555555555555'
    const marker = `<sup data-fn="${id}" class="fn"><a href="#${id}" id="${id}-link">1</a></sup>`
    win.setContent(`<!-- wp:paragraph -->\n<p>Body${marker}</p>\n<!-- /wp:paragraph -->\n\n<!-- wp:footnotes /-->`,
      JSON.stringify([{ id, content: 'A note.' }]))
    editor.commands.insertContentAt(1, 'x')
    const snapshot = win.flushContent()
    assert.match(snapshot.html, /^<!-- wp:paragraph -->\n<p>xBody<sup/)
    assert.ok(snapshot.html.endsWith('\n\n<!-- wp:footnotes /-->'), snapshot.html)
    assert.doesNotMatch(snapshot.html, /wp-block-footnotes/)
    assert.deepEqual(JSON.parse(snapshot.footnotes), [{ id, content: 'A note.' }])
  })

  test('returns a code-view edit the debounce has not posted yet', () => {
    win.setContent('<p>Start</p>', '')
    const button = win.document.getElementById('btn-code-view')
    button.click()
    const area = win.document.getElementById('code-editor')
    const typed = '<!-- wp:paragraph -->\n<p>From code view</p>\n<!-- /wp:paragraph -->'
    area.value = typed
    area.dispatchEvent(new win.Event('input'))
    const snapshot = win.flushContent()
    button.click()
    assert.ok(snapshot, 'expected a snapshot')
    assert.equal(snapshot.html, typed)
  })
})

describe('a code-view edit saves what Quill writes', () => {
  const src = '<!-- wp:paragraph -->\n<p>Note.</p>\n<!-- /wp:paragraph -->\n\n<!-- wp:heading -->\n<h2 class="wp-block-heading">The Value</h2>\n<!-- /wp:heading -->'
  const saved = '<!-- wp:paragraph {"className":"callout"} -->\n<p class="callout">Note.</p>\n<!-- /wp:paragraph -->\n\n<!-- wp:heading -->\n<h2 class="wp-block-heading">The Value</h2>\n<!-- /wp:heading -->'
  const button = () => win.document.getElementById('btn-code-view')
  const area = () => win.document.getElementById('code-editor')

  function addClassInCodeView() {
    win.setContent(src, '')
    button().click()
    area().value = area().value.replace('<p>Note.', '<p class="callout">Note.')
    area().dispatchEvent(new win.Event('input'))
  }

  test('a save with code view open gets the class into the comment, without the blank lines', () => {
    addClassInCodeView()
    const snapshot = win.flushContent()
    button().click()
    assert.equal(snapshot.html, saved)
  })

  test('a save with code view open still flushes once the debounce has posted', async () => {
    addClassInCodeView()
    await wait(650)
    const snapshot = win.flushContent()
    button().click()
    assert.ok(snapshot, 'expected a snapshot')
    assert.equal(snapshot.html, saved)
  })

  test('the toolbar stays disabled through a save with code view open', () => {
    addClassInCodeView()
    win.flushContent()
    const enabled = Array.from(win.document.getElementById('toolbar').querySelectorAll('button:not(#btn-code-view), select'))
      .filter(el => !el.disabled).map(el => el.id || el.title || el.className)
    button().click()
    assert.deepEqual(enabled, [])
  })

  test('leaving code view after an edit posts what Quill writes', () => {
    addClassInCodeView()
    button().click()
    assert.equal(sentToSwift.at(-1), saved)
    assert.equal(win.getContent(), saved)
  })

  test('a footnote marker deleted and restored in code view keeps its body across saves', () => {
    const id = 'fn-11111111-2222-4333-8444-555555555555'
    const marker = `<sup data-fn="${id}" class="fn"><a href="#${id}" id="${id}-link">1</a></sup>`
    win.setContent(`<!-- wp:paragraph -->\n<p>Body${marker}</p>\n<!-- /wp:paragraph -->\n\n<!-- wp:footnotes /-->`,
      JSON.stringify([{ id, content: 'A note.' }]))
    button().click()
    const withMarker = area().value
    area().value = withMarker.replace(/<sup[\s\S]*?<\/sup>/, '')
    area().dispatchEvent(new win.Event('input'))
    win.flushContent()
    area().value = withMarker
    area().dispatchEvent(new win.Event('input'))
    const snapshot = win.flushContent()
    button().click()
    assert.deepEqual(JSON.parse(snapshot.footnotes), [{ id, content: 'A note.' }])
  })

  test('code view opened and closed with no edit keeps the post byte for byte', () => {
    win.setContent(src, '')
    button().click()
    button().click()
    assert.equal(win.getContent(), src)
    assert.equal(win.flushContent(), null)
  })
})

function _depthOf($pos, typeName) {
  for (let d = $pos.depth; d > 0; d--) if ($pos.node(d).type.name === typeName) return d
  return -1
}

describe('insertImage with a library caption', () => {
  const images = () => {
    const found = []
    editor.state.doc.descendants(n => { if (n.type.name === 'image') found.push(n) })
    return found
  }
  const insert = caption => {
    win.setContent('<p></p>', '')
    win.insertImage('https://example.com/a.jpg', 7, 'Alt', 800, caption)
    return win.getContent()
  }

  test('links and bold in the caption are kept', () => {
    const html = insert('Photo by <a href="https://example.com/jane">Jane</a> and <strong>friends</strong>')
    assert.match(html, /<figcaption class="wp-element-caption">Photo by <a href="https:\/\/example\.com\/jane">Jane<\/a> and <strong>friends<\/strong><\/figcaption>/)
    assert.equal(images().length, 1)
  })

  test('the caret ends in a paragraph after the image, not in the caption', () => {
    insert('A caption')
    const { $from } = editor.state.selection
    assert.equal($from.parent.type.name, 'paragraph')
    assert.equal(_depthOf($from, 'image'), -1)
  })

  test('block markup in a caption stays inside one image', () => {
    insert('<p>One</p><p>Two</p>')
    const found = images()
    assert.equal(found.length, 1)
    assert.match(found[0].textContent, /One/)
    assert.match(found[0].textContent, /Two/)
  })

  test('a script handler in the caption is not carried', () => {
    const html = insert('<a href="https://example.com" onclick="window.ran = true">Credit</a>')
    assert.match(html, />Credit<\/a>/)
    assert.doesNotMatch(html, /onclick/)
  })

  test('inserted partway through a paragraph, the caption goes in the image, not the text after it', () => {
    win.setContent('<p>Hello world</p>', '')
    editor.commands.setTextSelection(4)
    win.insertImage('https://example.com/a.jpg', 7, 'Alt', 800, 'NEWCAP')
    const found = images()
    assert.equal(found.length, 1)
    assert.equal(found[0].textContent, 'NEWCAP')
    assert.doesNotMatch(editor.state.doc.textContent.replace('NEWCAP', ''), /NEWCAP/)
    assert.match(editor.state.doc.textContent, /Hel/)
    assert.match(editor.state.doc.textContent, /lo world/)
  })

  test('no caption leaves no figcaption', () => {
    assert.doesNotMatch(insert(null), /<figcaption/)
    assert.doesNotMatch(insert(''), /<figcaption/)
  })

  const shape = () => {
    const parts = []
    editor.state.doc.forEach(n => parts.push(n.type.name === 'image' ? `image(${n.textContent})` : n.type.name))
    return parts.join(' | ')
  }

  test('the image keeps its source, media id and alt, and the caret paragraph follows it', () => {
    insert('Credit')
    const [image] = images()
    assert.equal(image.attrs.src, 'https://example.com/a.jpg')
    assert.equal(image.attrs.mediaId, 7)
    assert.equal(image.attrs.alt, 'Alt')
    assert.equal(shape(), 'image(Credit) | paragraph')
  })

  test('two block paragraphs flatten into the one image caption', () => {
    insert('<p>One</p><p>Two</p>')
    assert.equal(shape(), 'image(OneTwo) | paragraph')
  })

  test('a caption that parses to nothing inserts a plain image', () => {
    for (const caption of ['<p></p>', '   ', '<script>window.ran = true</script>']) {
      insert(caption)
      assert.equal(images().length, 1, caption)
      assert.equal(images()[0].textContent, '', caption)
      assert.doesNotMatch(win.getContent(), /<figcaption[^>]*>\S/, caption)
    }
  })

  test('in a table cell the caption is dropped and an inline image goes in', () => {
    win.setContent('<table><tbody><tr><td><p>cell</p></td></tr></tbody></table>', '')
    editor.commands.setTextSelection(4)
    win.insertImage('https://example.com/a.jpg', 7, 'Alt', 800, 'Dropped caption')
    const inline = []
    editor.state.doc.descendants((n, pos) => {
      if (n.type.name === 'inlineImage') inline.push(editor.state.doc.resolve(pos).parent.type.name)
    })
    assert.deepEqual(inline, ['paragraph'])
    assert.equal(images().length, 0)
    assert.doesNotMatch(editor.state.doc.textContent, /Dropped caption/)
  })
})

describe('setContent history', () => {
  test('a freshly loaded post has nothing to undo', () => {
    win.setContent('<p>Loaded post</p>', '[]')
    assert.equal(editor.can().undo(), false)
    assert.equal(win.document.querySelector('[data-cmd="undo"]').disabled, true)
  })

  test('loading another post drops the previous post\'s undo history', () => {
    win.setContent('<p>Post A</p>', '[]')
    typeAtEnd(' edited')
    assert.equal(editor.can().undo(), true)
    win.setContent('<p>Post B</p>', '[]')
    assert.equal(editor.can().undo(), false)
    assert.equal(win.document.querySelector('[data-cmd="undo"]').disabled, true)
  })

  test('keepHistory lets a replacement inside the open post be undone', () => {
    win.setContent('<p>Original</p>', '[]')
    win.setContent('<p>Generated</p>', '[]', true)
    assert.equal(editor.can().undo(), true)
    editor.commands.undo()
    assert.equal(editor.getText(), 'Original')
  })
})

// A block whose markup leaves an inline tag open must not hand it to the blocks after it: the
// whole post is one HTML parse, and the parser reopens an unclosed <a> or <b> in every later
// block. Gutenberg parses block by block, so only the bad block is invalid there.
describe('an unclosed inline tag stays inside its own block', () => {
  const leaky = [
    '<!-- wp:paragraph -->\n<p>Type here.</p>\n<!-- /wp:paragraph -->',
    '<!-- wp:paragraph -->\n<p>A sentence with an <a href="https://example.com">unclosed link.</p>\n<!-- /wp:paragraph -->',
    '<!-- wp:heading -->\n<h2 class="wp-block-heading">A heading after it</h2>\n<!-- /wp:heading -->',
    '<!-- wp:paragraph -->\n<p>Ordinary paragraph.</p>\n<!-- /wp:paragraph -->',
    '<!-- wp:list -->\n<ul class="wp-block-list"><!-- wp:list-item -->\n<li>List item</li>\n<!-- /wp:list-item --></ul>\n<!-- /wp:list -->',
  ].join('\n\n')

  test('an edit elsewhere saves the later blocks without the link', () => {
    win.setContent(leaky, '')
    editor.commands.insertContentAt(1, 'X')
    const html = win.flushContent().html
    assert.match(html, /<p>XType here\.<\/p>/)
    assert.match(html, /<p>A sentence with an <a href="https:\/\/example\.com">unclosed link\.<\/a><\/p>/)
    assert.match(html, /<h2 class="wp-block-heading">A heading after it<\/h2>/)
    assert.match(html, /<p>Ordinary paragraph\.<\/p>/)
    assert.match(html, /<li>List item<\/li>/)
  })

  test('an unedited post still saves byte for byte', () => {
    win.setContent(leaky, '')
    assert.equal(win.getContent(), leaky)
  })

  test('an unclosed bold typed in code view stays in its block', () => {
    win.setContent('<!-- wp:paragraph -->\n<p>Start</p>\n<!-- /wp:paragraph -->', '')
    const button = win.document.getElementById('btn-code-view')
    button.click()
    const area = win.document.getElementById('code-editor')
    area.value = '<!-- wp:paragraph -->\n<p><b>leaky bold</p>\n<!-- /wp:paragraph -->\n\n' +
      '<!-- wp:heading -->\n<h2 class="wp-block-heading">Heading</h2>\n<!-- /wp:heading -->\n\n' +
      '<!-- wp:quote -->\n<blockquote class="wp-block-quote"><!-- wp:paragraph -->\n<p>Quoted</p>\n<!-- /wp:paragraph --></blockquote>\n<!-- /wp:quote -->'
    area.dispatchEvent(new win.Event('input'))
    button.click()
    const html = win.getContent()
    assert.match(html, /<p><strong>leaky bold<\/strong><\/p>/)
    assert.match(html, /<h2 class="wp-block-heading">Heading<\/h2>/)
    assert.match(html, /<p>Quoted<\/p>/)
  })

  test('a preserved block keeps its own unclosed tag, and the block after it is not touched', () => {
    const acme = '<!-- wp:acme/widget -->\n<div class="acme"><b>Widget</div>\n<!-- /wp:acme/widget -->'
    win.setContent(acme + '\n\n<!-- wp:paragraph -->\n<p>After</p>\n<!-- /wp:paragraph -->', '')
    editor.commands.insertContentAt(editor.state.doc.content.size - 1, '!')
    const html = win.flushContent().html
    assert.ok(html.startsWith(acme), html)
    assert.match(html, /<p>After!<\/p>/)
  })

  test('an unclosed comment after the tag does not stop the post loading', () => {
    win.setContent('<!-- wp:paragraph --><p>Before</p><!-- /wp:paragraph -->', '')
    win.setContent('<!-- wp:paragraph --><p>Bad <b>bold</p><!-- unfinished<!-- /wp:paragraph -->', '')
    assert.match(editor.getText(), /Bad bold/)
  })

  test('a block Quill preserves inside a container keeps its inner markup untouched', () => {
    // Its bytes stay as they are; the tag it leaves open is closed only after its own delimiter.
    const box = '<!-- wp:acme/box --><div class="acme"><!-- wp:paragraph --><p>in <b>widget</p><!-- /wp:paragraph --><!-- wp:paragraph --><p>second</p><!-- /wp:paragraph --></div><!-- /wp:acme/box -->'
    const nested = '<!-- wp:columns --><div class="wp-block-columns"><!-- wp:column --><div class="wp-block-column">' + box + '</div><!-- /wp:column --></div><!-- /wp:columns -->'
    assert.equal(win.closeLeakingTags(nested, win.parseBlocks), nested.replace(box, box + '</b>'))
  })

  test('an unclosed tag inside a Group stays inside its paragraph', () => {
    win.setContent('<!-- wp:group -->\n<div class="wp-block-group"><!-- wp:paragraph -->\n<p>In <em>group</p>\n<!-- /wp:paragraph -->\n\n' +
      '<!-- wp:paragraph -->\n<p>Second</p>\n<!-- /wp:paragraph --></div>\n<!-- /wp:group -->\n\n' +
      '<!-- wp:paragraph -->\n<p>Outside</p>\n<!-- /wp:paragraph -->', '')
    editor.commands.insertContentAt(editor.state.doc.content.size - 1, '!')
    const html = win.flushContent().html
    assert.match(html, /<p>In <em>group<\/em><\/p>/)
    assert.match(html, /<p>Second<\/p>/)
    assert.match(html, /<p>Outside!<\/p>/)
  })
})

// The two functions closeLeakingTags is built from, checked on exact strings: which tags count as
// left open, the order their closers come in, and where in the block they are written.
describe('leakingTagClosers and closeLeakingTags, exactly', () => {
  const P = inner => `<!-- wp:paragraph -->\n${inner}\n<!-- /wp:paragraph -->`

  test('closers come innermost first, and only for tags still open', () => {
    assert.equal(win.leakingTagClosers('<p>a <b>b <em>c <a href="x">d</p>'), '</a></em></b>')
    assert.equal(win.leakingTagClosers('<p><a href="x">l</a> <b>b</b> <i>i</i></p>'), '')
    assert.equal(win.leakingTagClosers('<p><b><i>x</b> y</p>'), '</i>')
  })

  test('a stray closer closes nothing, and tag names are matched in any case', () => {
    assert.equal(win.leakingTagClosers('<p></b><i>x</p>'), '</i>')
    assert.equal(win.leakingTagClosers('<P><B>x</P>'), '</b>')
  })

  test('tags that only start like a leaking one are not counted', () => {
    assert.equal(win.leakingTagClosers('<p>a<br>b<abbr>c</abbr><span>d</span><strong>e</strong><sup>1</sup><sub>2</sub><img src="x"><ul><li>f</li></ul><embed src="y"></p>'), '')
    assert.equal(win.leakingTagClosers('<p><strong>open<u>u</p>'), '</u></strong>')
  })

  test('the closers are written after the block’s last element, before its trailing newline', () => {
    const src = P('<p>x <b>y <em>z</p>') + '\n\n' + P('<p>next</p>')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks),
      P('<p>x <b>y <em>z</p></em></b>') + '\n\n' + P('<p>next</p>'))
  })

  test('every leaking block is closed in place, at the top level and inside a Group, and nothing else moves', () => {
    const group = '<!-- wp:group -->\n<div class="wp-block-group">' + P('<p>in <i>group</p>') + '\n\n' + P('<p>second</p>') + '</div>\n<!-- /wp:group -->'
    const src = [P('<p>one <a href="u">link</p>'), '<!-- wp:separator /-->', group, P('<p>last <s>struck</p>')].join('\n\n')
    const want = [P('<p>one <a href="u">link</p></a>'), '<!-- wp:separator /-->',
      group.replace('<p>in <i>group</p>', '<p>in <i>group</p></i>'), P('<p>last <s>struck</p></s>')].join('\n\n')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks), want)
  })

  // 2026-12-09 #23: a tag left open in classic (undelimited) markup spread into every block after it,
  // because only delimited blocks were closed. A classic run is closed at its own end.
  test('a tag left open in a classic run is closed at the run’s end, before the next block', () => {
    const src = '<p>Unclosed <strong>bold paragraph\n\n' + P('<p>Closing.</p>')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks),
      '<p>Unclosed <strong>bold paragraph</strong>\n\n' + P('<p>Closing.</p>'))
    const italic = '<p>Open <em>italic never closed</p>\n' + P('<p>Separate block.</p>')
    assert.equal(win.closeLeakingTags(italic, win.parseBlocks),
      '<p>Open <em>italic never closed</p></em>\n' + P('<p>Separate block.</p>'))
  })

  test('a classic run that closes its own tags is left alone', () => {
    const src = '<p>Fine <b>bold</b></p>\n\n' + P('<p>next</p>')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks), src)
  })

  // Only leaf blocks were closed, so a tag a container's own markup left open leaked on.
  test('a tag left open in a quote citation is closed after the quote', () => {
    const quote = '<!-- wp:quote --><blockquote class="wp-block-quote"><!-- wp:paragraph --><p>Q</p><!-- /wp:paragraph --><cite>By <a href="https://x.test">Someone</cite></blockquote><!-- /wp:quote -->'
    const src = quote + '\n\n' + P('<p>After</p>')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks),
      quote.replace('</blockquote><!-- /wp:quote -->', '</blockquote></a><!-- /wp:quote -->') + '\n\n' + P('<p>After</p>'))
  })

  test('a tag left open in a Details summary is closed after the Details, inner blocks untouched', () => {
    const details = '<!-- wp:details --><details class="wp-block-details"><summary><b>T</summary><!-- wp:paragraph --><p>Body</p><!-- /wp:paragraph --></details><!-- /wp:details -->'
    const src = details + '\n\n' + P('<p>After</p>')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks),
      details.replace('</details><!-- /wp:details -->', '</details></b><!-- /wp:details -->') + '\n\n' + P('<p>After</p>'))
  })

  // The item's own text is everything but its nested list, whose own leak is closed inside it.
  test('a list item and the list nested in it are each closed at their own end', () => {
    const src = '<!-- wp:list --><ul class="wp-block-list"><!-- wp:list-item --><li><b>Item<!-- wp:list --><ul class="wp-block-list"><!-- wp:list-item --><li><i>child</li><!-- /wp:list-item --></ul><!-- /wp:list --></li><!-- /wp:list-item --></ul><!-- /wp:list -->'
    assert.equal(win.closeLeakingTags(src, win.parseBlocks), src
      .replace('<li><i>child</li><!-- /wp:list-item -->', '<li><i>child</li></i><!-- /wp:list-item -->')
      .replace('</ul><!-- /wp:list --></li><!-- /wp:list-item -->', '</ul><!-- /wp:list --></li></b><!-- /wp:list-item -->'))
  })

  // A preserved block nested in a container is parsed from the live markup, so what it leaves
  // open is closed just after its own delimiter, and its own bytes stay as they were.
  test('a preserved block nested in a container is closed after its delimiter, its bytes unchanged', () => {
    const widget = '<!-- wp:acme/widget --><div class="wp-block-acme-widget"><b>Bold</div><!-- /wp:acme/widget -->'
    const src = '<!-- wp:columns --><div class="wp-block-columns"><!-- wp:column --><div class="wp-block-column">' + widget +
      '</div><!-- /wp:column --></div><!-- /wp:columns -->\n\n' + P('<p>After</p>')
    const out = win.closeLeakingTags(src, win.parseBlocks)
    assert.equal(out, src.replace(widget, widget + '</b>'))
  })

  test('each leak saves closed off once edited: the paragraph after a quote, a Details or a column stays plain', () => {
    const cases = [
      '<!-- wp:quote --><blockquote class="wp-block-quote"><!-- wp:paragraph --><p>Q</p><!-- /wp:paragraph --><cite>By <a href="https://x.test">Someone</cite></blockquote><!-- /wp:quote -->',
      '<!-- wp:details --><details class="wp-block-details"><summary><b>T</summary><!-- wp:paragraph --><p>Body</p><!-- /wp:paragraph --></details><!-- /wp:details -->',
      '<!-- wp:columns --><div class="wp-block-columns"><!-- wp:column --><div class="wp-block-column"><!-- wp:acme/widget --><div class="wp-block-acme-widget"><b>Bold</div><!-- /wp:acme/widget --></div><!-- /wp:column --></div><!-- /wp:columns -->',
    ]
    for (const lead of cases) {
      win.setContent(lead + '\n\n' + P('<p>After</p>'), '')
      editor.commands.insertContentAt(editor.state.doc.content.size - 1, 'z')
      assert.match(win.flushContent().html, /\n<p>Afterz<\/p>\n<!-- \/wp:paragraph -->$/, lead.slice(0, 20))
    }
  })

  test('a post with nothing left open comes back as the same string', () => {
    const src = P('<p>a <b>b</b> <a href="x">c</a></p>') + '\n\n' + P('<p>d</p>')
    assert.equal(win.closeLeakingTags(src, win.parseBlocks), src)
  })

  test('an edit saves the leaking block closed off and every other block byte for byte', () => {
    const blocks = [
      P('<p>Type here.</p>'),
      P('<p>A sentence with an <a href="https://example.com">unclosed link.</p>'),
      '<!-- wp:heading -->\n<h2 class="wp-block-heading">A heading after it</h2>\n<!-- /wp:heading -->',
      P('<p>Ordinary paragraph.</p>'),
    ]
    win.setContent(blocks.join('\n\n'), '')
    editor.commands.insertContentAt(1, 'X')
    assert.equal(win.flushContent().html, [
      P('<p>XType here.</p>'),
      P('<p>A sentence with an <a href="https://example.com">unclosed link.</a></p>'),
      blocks[2], blocks[3],
    ].join('\n\n'))
  })
})

// Edit → Find → Find Next / Find Previous (⌘G, ⇧⌘G): Swift calls window.findNext / findPrevious.
describe('findNext and findPrevious from the Edit menu', () => {
  const bar = () => win.document.getElementById('find-bar')
  const count = () => win.document.getElementById('find-count').textContent
  // The paragraph holding the one match drawn as active, so a step is pinned to its match.
  const activeLine = () => {
    const active = Array.from(win.document.querySelectorAll('.ProseMirror .find-match-active'))
    assert.equal(active.length, 1, 'exactly one active match')
    return active[0].closest('p').textContent
  }
  const close = () => win.document.getElementById('find-close').click()

  function loadWithQuery() {
    win.setContent('<p>cat one</p><p>cat two</p><p>cat three</p>', '[]')
    win.getSelection().removeAllRanges()
    win.document.getElementById('find-input').value = 'cat'
    assert.equal(bar().classList.contains('visible'), false)
  }

  test('findNext with the bar closed opens it on the first match without stepping', () => {
    loadWithQuery()
    try {
      win.findNext()
      assert.equal(bar().classList.contains('visible'), true)
      assert.equal(count(), '1 of 3')
      assert.equal(activeLine(), 'cat one')
    } finally {
      close()
    }
  })

  test('findPrevious with the bar closed opens it on the first match too', () => {
    loadWithQuery()
    try {
      win.findPrevious()
      assert.equal(bar().classList.contains('visible'), true)
      assert.equal(count(), '1 of 3')
      assert.equal(activeLine(), 'cat one')
    } finally {
      close()
    }
  })

  test('with the bar open they step through the matches in order and wrap both ways', () => {
    loadWithQuery()
    try {
      win.findNext()
      const steps = []
      for (const step of [win.findNext, win.findNext, win.findNext, win.findPrevious, win.findPrevious]) {
        step()
        steps.push([count(), activeLine()])
      }
      assert.deepEqual(steps, [
        ['2 of 3', 'cat two'],
        ['3 of 3', 'cat three'],
        ['1 of 3', 'cat one'],
        ['3 of 3', 'cat three'],
        ['2 of 3', 'cat two'],
      ])
    } finally {
      close()
    }
  })

  test('in code view they do nothing and the bar stays closed', () => {
    loadWithQuery()
    win.toggleCodeView()
    try {
      win.findNext()
      win.findPrevious()
      assert.equal(bar().classList.contains('visible'), false)
    } finally {
      win.toggleCodeView()
    }
  })
})

// View → Show/Hide Code View: Swift calls window.toggleCodeView and names the item from codeViewChanged.
describe('toggleCodeView and codeViewChanged', () => {
  const shown = () => ({
    editor: win.document.getElementById('editor').style.display,
    code: win.document.getElementById('code-editor').style.display,
    button: win.document.getElementById('btn-code-view').classList.contains('active'),
  })

  test('toggleCodeView enters and leaves code view, posting true then false', () => {
    win.setContent('<p>Body</p>', '[]')
    codeViewPosts.length = 0
    win.toggleCodeView()
    try {
      assert.deepEqual(codeViewPosts, [true])
      assert.deepEqual(shown(), { editor: 'none', code: 'block', button: true })
      assert.match(win.getContent(), /<p>Body<\/p>/)
    } finally {
      win.toggleCodeView()
    }
    assert.deepEqual(codeViewPosts, [true, false])
    assert.deepEqual(shown(), { editor: '', code: 'none', button: false })
  })

  test('the toolbar button posts the same pair', () => {
    win.setContent('<p>Body</p>', '[]')
    codeViewPosts.length = 0
    const button = win.document.getElementById('btn-code-view')
    button.click()
    button.click()
    assert.deepEqual(codeViewPosts, [true, false])
  })

  test('loading a post with code view open leaves it and posts false', () => {
    win.setContent('<p>First</p>', '[]')
    win.toggleCodeView()
    codeViewPosts.length = 0
    win.setContent('<p>Second</p>', '[]')
    assert.deepEqual(codeViewPosts, [false])
    assert.deepEqual(shown(), { editor: '', code: 'none', button: false })
    assert.equal(editor.getText(), 'Second')
  })
})

// The Outline list's Edit → Undo / Redo are enabled from historyChanged, which posts only when the
// pair changes; every load must post it again, because Swift's copy may belong to the last post.
describe('historyChanged on load', () => {
  test('a load posts the pair, ending on nothing to undo or redo', () => {
    win.setContent('<p>A</p>', '[]')
    assert.deepEqual(historyPosts.at(-1), { undo: false, redo: false })
    const count = historyPosts.length
    win.setContent('<p>B</p>', '[]')
    assert.ok(historyPosts.length > count, 'the second load posted too')
    assert.deepEqual(historyPosts.at(-1), { undo: false, redo: false })
  })

  // The case only the reset of _historySent in setContent covers: a keepHistory load whose own
  // transactions leave the pair as it was, so nothing else would post it.
  test('a keepHistory load posts the pair even when it has not changed', () => {
    win.setContent('<p>Original</p>', '[]')
    typeAtEnd(' typed')
    assert.deepEqual(historyPosts.at(-1), { undo: true, redo: false })
    const count = historyPosts.length
    win.setContent('<p>Generated</p>', '[]', true)
    assert.ok(historyPosts.length > count, 'the load posted the unchanged pair')
    assert.deepEqual(historyPosts.at(-1), { undo: true, redo: false })
  })
})
