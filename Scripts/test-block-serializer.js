'use strict'

const { test, describe, after } = require('node:test')
const assert = require('node:assert/strict')
const fs = require('fs')
const path = require('path')

function loadParser() {
  return require('../Sources/QuillKit/Resources/block-parser.js')
}

describe('block parser', () => {
  test('parses a delimited paragraph', () => {
    const blocks = loadParser().parseBlocks('<!-- wp:paragraph --><p>Hi</p><!-- /wp:paragraph -->')
    const real = blocks.filter(b => b.blockName)
    assert.equal(real.length, 1)
    assert.equal(real[0].blockName, 'core/paragraph')
    assert.equal(real[0].innerHTML.trim(), '<p>Hi</p>')
  })

  test('parses undelimited HTML as a freeform block', () => {
    const blocks = loadParser().parseBlocks('<p>Classic</p>')
    assert.equal(blocks.length, 1)
    assert.equal(blocks[0].blockName, null)
  })
})

describe('serializeAttributes matches WordPress', () => {
  const { serializeAttributes } = require('../Sources/QuillKit/Resources/editor-transforms.js')
  const validator = require('./wp-validator.js')
  const { serializeRawBlock } = require('@wordpress/blocks')
  const reference = attrs => {
    const out = serializeRawBlock({ blockName: 'core/a', attrs, innerBlocks: [], innerContent: [] })
    return out.slice('<!-- wp:a '.length, -' /-->'.length)
  }
  after(() => validator.close())

  const cases = [
    ['an ampersand', { url: 'https://y.test/?v=a&t=10s' }],
    ['angle brackets', { a: '<b>' }],
    ['a double hyphen', { b: 'x--y' }],
    ['an odd run of hyphens', { b: '---' }],
    ['an even run of hyphens', { b: '----' }],
    ['a comment opener and closer', { b: '<!-- x -->' }],
    ['a backslash', { a: 'c:\\path' }],
    ['an embedded quote', { b: 'say "hi"' }],
    ['a backslash before a quote', { b: '\\"' }],
    ['a trailing backslash', { b: 'end\\' }],
    ['a newline and a tab', { b: 'a\n\tb' }],
    ['a line separator and an emoji', { b: '\u2028😀é' }],
    ['a special character in a key', { 'k<-->&"': 1 }],
    ['nested objects and arrays', { a: [1, -1, 'x--', { c: null, d: true }], e: 0.1, f: 1e21 }],
  ]
  for (const [name, attrs] of cases) {
    test(name, () => assert.equal(serializeAttributes(attrs), reference(attrs)))
  }

  test('2,000 generated attribute objects', () => {
    let seed = 20260926
    const rand = () => {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff
      return seed / 0x80000000
    }
    const pieces = ['-', '--', '<', '>', '&', '\\', '"', "'", '/', 'a', ' ', '\n', '\u2028', '😀', '{', '}', '\u00a0']
    const text = () => Array.from({ length: Math.floor(rand() * 8) }, () => pieces[Math.floor(rand() * pieces.length)]).join('')
    const value = depth => {
      const kind = Math.floor(rand() * (depth > 1 ? 4 : 6))
      if (kind === 0) return text()
      if (kind === 1) return Math.floor(rand() * 200) - 100
      if (kind === 2) return rand() < 0.5
      if (kind === 3) return null
      if (kind === 4) return Array.from({ length: Math.floor(rand() * 3) }, () => value(depth + 1))
      return Object.fromEntries(Array.from({ length: Math.floor(rand() * 3) }, () => [text(), value(depth + 1)]))
    }
    for (let i = 0; i < 2000; i++) {
      const attrs = Object.fromEntries(Array.from({ length: 1 + Math.floor(rand() * 3) }, () => [text(), value(0)]))
      assert.equal(serializeAttributes(attrs), reference(attrs), JSON.stringify(attrs))
    }
  })
})

function loadDescriptors() {
  const src = fs.readFileSync(
    path.resolve(__dirname, '../Sources/QuillKit/Resources/block-descriptors.js'), 'utf8')
  const sandbox = {}
  new Function('module', 'exports', src + '\nmodule.exports = { BLOCK_DESCRIPTORS, descriptorFor }')(
    sandbox, sandbox)
  return sandbox.exports
}

describe('block descriptors', () => {
  const { descriptorFor } = loadDescriptors()

  test('maps heading to core/heading with its level attribute', () => {
    const d = descriptorFor('heading')
    assert.equal(d.blockName, 'core/heading')
    assert.equal(d.shape, 'text')
    const el = { tagName: 'H3', className: 'wp-block-heading', getAttribute: () => null }
    assert.deepEqual(d.attrsFrom(el), { level: 3 })
  })

  test('maps paragraph to core/paragraph with no attributes', () => {
    const d = descriptorFor('paragraph')
    assert.equal(d.blockName, 'core/paragraph')
    const el = { tagName: 'P', className: '', getAttribute: () => null }
    assert.deepEqual(d.attrsFrom(el), {})
  })

  test('returns null for an unknown node', () => {
    assert.equal(descriptorFor('nonesuch'), null)
  })

  // core/heading's level defaults to 2 and core omits a default, so emitting it
  // put a key in every h2's comment that WordPress itself never writes.
  test('level 2 headings emit no level, the way core writes them', () => {
    const el = { tagName: 'H2', className: '', getAttribute: () => null }
    assert.deepEqual(descriptorFor('heading').attrsFrom(el), {})
  })

  test('every other level is emitted', () => {
    for (const tag of ['H1', 'H3', 'H4', 'H5', 'H6']) {
      const el = { tagName: tag, className: '', getAttribute: () => null }
      assert.deepEqual(descriptorFor('heading').attrsFrom(el), { level: parseInt(tag.slice(1), 10) })
    }
  })
})

function loadTransforms() {
  return require('../Sources/QuillKit/Resources/editor-transforms.js')
}

describe('blockSourceSlices', () => {
  const { blockSourceSlices } = loadTransforms()
  const parse = loadParser().parseBlocks
  const slices = src => blockSourceSlices(src, parse)

  test('a canonical block yields an exact slice of the original', () => {
    const src = '<!-- wp:heading {"level":2} --><h2>T</h2><!-- /wp:heading -->'
    const out = slices(src)
    assert.equal(out.length, 1)
    assert.equal(out[0].source, src)
    assert.equal(out[0].blockName, 'core/heading')
    assert.equal(out[0].attrsJSON, '{"level":2}')
  })

  test('slices concatenate back to the original', () => {
    const src = '<p>Classic</p><!-- wp:separator /--><p>More</p>'
    assert.equal(slices(src).map(s => s.source).join(''), src)
  })

  test('inter-block whitespace is preserved as a freeform slice', () => {
    const src = '<!-- wp:paragraph --><p>A</p><!-- /wp:paragraph -->\n\n<!-- wp:calendar /-->'
    const out = slices(src)
    assert.equal(out.map(s => s.source).join(''), src)
    assert.ok(out.some(s => s.blockName === null && s.source === '\n\n'))
  })

  test('a non-canonical self-closing block does not derail the blocks after it', () => {
    const src = '<!-- wp:calendar  /-->\n\n<!-- wp:paragraph -->\n<p>A</p>\n<!-- /wp:paragraph -->\n\n<!-- wp:paragraph -->\n<p>B</p>\n<!-- /wp:paragraph -->'
    const out = slices(src)
    assert.equal(out.map(s => s.source).join(''), src)
    const named = out.filter(s => s.blockName)
    assert.deepEqual(named.map(s => s.blockName), ['core/calendar', 'core/paragraph', 'core/paragraph'])
    assert.equal(named[0].source, '<!-- wp:calendar  /-->')
  })

  test('a non-canonical opening comment keeps its own bytes', () => {
    const src = '<!-- wp:paragraph  {"dropCap":true} -->\n<p>A</p>\n<!-- /wp:paragraph -->'
    const out = slices(src)
    assert.equal(out.length, 1)
    assert.equal(out[0].source, src)
  })

  test('a nested block does not end its parent early', () => {
    const src = '<!-- wp:group -->\n<div class="wp-block-group"><!-- wp:paragraph -->\n<p>A</p>\n<!-- /wp:paragraph --></div>\n<!-- /wp:group -->\n\n<!-- wp:paragraph -->\n<p>B</p>\n<!-- /wp:paragraph -->'
    const out = slices(src).filter(s => s.blockName)
    assert.deepEqual(out.map(s => s.blockName), ['core/group', 'core/paragraph'])
    assert.equal(out[0].source, '<!-- wp:group -->\n<div class="wp-block-group"><!-- wp:paragraph -->\n<p>A</p>\n<!-- /wp:paragraph --></div>\n<!-- /wp:group -->')
  })

  test('a self-closing block yields an exact slice', () => {
    const src = '<!-- wp:calendar /-->'
    const out = slices(src)
    assert.equal(out[0].source, src)
  })

  test('freeform content is reported with a null blockName', () => {
    const out = slices('<p>Classic</p>')
    assert.equal(out.length, 1)
    assert.equal(out[0].blockName, null)
  })

  test('non-canonical attribute formatting keeps its own bytes', () => {
    const src = '<!-- wp:column {"width":33.0} --><div class="wp-block-column"></div><!-- /wp:column -->'
    const out = slices(src)
    assert.equal(out[0].source, src)
  })

  test('a non-canonical block does not desynchronise the blocks after it', () => {
    const src = '<!-- wp:column {"width":33.0} --><div class="wp-block-column"></div><!-- /wp:column -->' +
                '<!-- wp:heading {"level":3} --><h3>After</h3><!-- /wp:heading -->'
    const out = slices(src)
    assert.equal(out.length, 2)
    assert.equal(out[1].source, '<!-- wp:heading {"level":3} --><h3>After</h3><!-- /wp:heading -->')
  })

  test('a nested block with non-canonical attrs keeps its own bytes', () => {
    const src = '<!-- wp:query {"x":1.0} --><div class="wp-block-query"><!-- wp:post-title --><h2>T</h2><!-- /wp:post-title --></div><!-- /wp:query -->' +
                '<!-- wp:heading {"level":3} --><h3>After</h3><!-- /wp:heading -->'
    const out = slices(src)
    assert.equal(out.length, 2)
    assert.equal(out[0].source, '<!-- wp:query {"x":1.0} --><div class="wp-block-query"><!-- wp:post-title --><h2>T</h2><!-- /wp:post-title --></div><!-- /wp:query -->')
    assert.equal(out[1].source, '<!-- wp:heading {"level":3} --><h3>After</h3><!-- /wp:heading -->')
  })

  test('a self-closing block with non-canonical attrs keeps its own bytes', () => {
    const src = '<!-- wp:calendar {"x":1e3} /--><!-- wp:heading {"level":3} --><h3>After</h3><!-- /wp:heading -->'
    const out = slices(src)
    assert.equal(out.length, 2)
    assert.equal(out[0].source, '<!-- wp:calendar {"x":1e3} /-->')
    assert.equal(out[1].source, '<!-- wp:heading {"level":3} --><h3>After</h3><!-- /wp:heading -->')
  })

  test('an unclosed block keeps its text and gains its closing comment', () => {
    const src = '<!-- wp:group -->\n<div class="wp-block-group">unclosed'
    const out = slices(src)
    assert.equal(out.length, 1)
    assert.ok(out[0].source.startsWith(src), 'the original bytes survive')
    assert.equal(out[0].source, src + '<!-- /wp:group -->')
  })

  test('nested unclosed blocks gain closers innermost first', () => {
    const src = '<!-- wp:group --><!-- wp:acme/x -->t'
    const out = slices(src)
    assert.equal(out.length, 1)
    assert.equal(out[0].source, src + '<!-- /wp:acme/x --><!-- /wp:group -->')
  })

  test('a stray close comment is left as freeform, the way the parser reads it', () => {
    const src = '<!-- /wp:paragraph --><p>After</p>'
    const out = slices(src)
    assert.equal(out.map(s => s.source).join(''), src)
    assert.deepEqual(out.map(s => s.blockName), [null])
  })
})

describe('blockSourceSlices over the real fixtures', () => {
  const { blockSourceSlices } = loadTransforms()
  const parse = loadParser().parseBlocks
  const dir = path.resolve(__dirname, 'fixtures')

  for (const name of fs.readdirSync(dir).filter(f => f.endsWith('.html'))) {
    test(`${name} slices concatenate back to the file`, () => {
      const src = fs.readFileSync(path.join(dir, name), 'utf8')
      const out = blockSourceSlices(src, parse)
      assert.equal(out.map(s => s.source).join(''), src)
    })
  }
})

describe('blockNeedsWrapping', () => {
  const { blockSourceSlices, blockNeedsWrapping } = loadTransforms()
  const parse = loadParser().parseBlocks
  const { JSDOM } = require('jsdom')
  const doc = new JSDOM('<body></body>').window.document
  const decide = src => blockSourceSlices(src, parse).map(s => blockNeedsWrapping(s, doc))

  // Every unmodeled block goes through the exact-slice wrapper, whatever its
  // markup looks like: one preservation path, and the only byte-exact one.
  test('a block with a wp-block class root is still wrapped, because Quill does not model it', () => {
    assert.deepEqual(decide('<!-- wp:spacer --><div class="wp-block-spacer"></div><!-- /wp:spacer -->'), [true])
  })

  test('a wp:html holding a wp-block classed element is wrapped, not dismantled', () => {
    assert.deepEqual(decide('<!-- wp:html --><div class="wp-block-foo">x</div><p>y</p><!-- /wp:html -->'), [true])
  })

  test('a paragraph is left alone even though its markup carries no class', () => {
    assert.deepEqual(decide('<!-- wp:paragraph --><p>Hi</p><!-- /wp:paragraph -->'), [false])
  })

  test('every block Quill models is left alone', () => {
    const modeled = [
      '<!-- wp:paragraph --><p>A</p><!-- /wp:paragraph -->',
      '<!-- wp:heading --><h2 class="wp-block-heading">H</h2><!-- /wp:heading -->',
      '<!-- wp:list --><ul class="wp-block-list"><!-- wp:list-item --><li>x</li><!-- /wp:list-item --></ul><!-- /wp:list -->',
      '<!-- wp:quote --><blockquote class="wp-block-quote"><!-- wp:paragraph --><p>q</p><!-- /wp:paragraph --></blockquote><!-- /wp:quote -->',
      '<!-- wp:code --><pre class="wp-block-code"><code>c</code></pre><!-- /wp:code -->',
      '<!-- wp:separator --><hr class="wp-block-separator has-alpha-channel-opacity"/><!-- /wp:separator -->',
    ]
    assert.deepEqual(decide(modeled.join('')), modeled.map(() => false))
  })

  // An older Quill let a block be inserted inside a pullquote. The pullquote node holds only
  // paragraphs and a citation, so loading one of those would push the block out and turn the
  // citation into a paragraph; it keeps its exact bytes instead.
  const PQ = inner => `<!-- wp:pullquote --><figure class="wp-block-pullquote"><blockquote>${inner}</blockquote></figure><!-- /wp:pullquote -->`

  test('a pullquote of paragraphs and a citation is left alone', () => {
    assert.deepEqual(decide(PQ('<p>a</p><p>b</p><cite>c</cite>')), [false])
  })

  test('a pullquote holding another block is wrapped', () => {
    assert.deepEqual(decide(PQ('<p>a</p><pre class="wp-block-preformatted">x</pre><cite>c</cite>')), [true])
    assert.deepEqual(decide(PQ('<p>a</p><!-- wp:preformatted --><pre class="wp-block-preformatted">x</pre><!-- /wp:preformatted -->')), [true])
  })

  test('a pullquote whose citation is not last is wrapped', () => {
    assert.deepEqual(decide(PQ('<cite>c</cite><p>a</p>')), [true])
  })

  test('a container holding such a pullquote is wrapped whole', () => {
    const src = '<!-- wp:group --><div class="wp-block-group">' + PQ('<p>a</p><pre class="wp-block-preformatted">x</pre>') + '</div><!-- /wp:group -->'
    assert.deepEqual(decide(src), [true])
  })

  // A block that saves no markup has no node to live in, whether or not Quill
  // models its name, so the modeled exemption must not reach it.
  test('a modeled block that saves no markup is wrapped', () => {
    assert.deepEqual(decide('<!-- wp:separator /-->'), [true])
  })

  test('a modeled block that does save markup is still left alone', () => {
    assert.deepEqual(decide('<!-- wp:separator --><hr class="wp-block-separator"/><!-- /wp:separator -->'), [false])
  })

  test('core/html is wrapped, because its markup has no wp-block class', () => {
    assert.deepEqual(decide('<!-- wp:html --><div class="promo">Hi</div><!-- /wp:html -->'), [true])
  })

  test('core/shortcode is wrapped, because it has no element at all', () => {
    assert.deepEqual(decide('<!-- wp:shortcode -->[gallery ids="1,2"]<!-- /wp:shortcode -->'), [true])
  })

  test('a self-closing dynamic block is wrapped', () => {
    assert.deepEqual(decide('<!-- wp:calendar /-->'), [true])
  })

  test('a page break is wrapped', () => {
    assert.deepEqual(decide('<!-- wp:nextpage --><!--nextpage--><!-- /wp:nextpage -->'), [true])
  })

  test('freeform prose is never wrapped', () => {
    assert.deepEqual(decide('<p>Classic</p>'), [false])
  })

  test('a container Quill does not model is wrapped whole, nested blocks and all', () => {
    const src = '<!-- wp:query --><div class="wp-block-query"><!-- wp:post-title /--></div><!-- /wp:query -->'
    assert.deepEqual(decide(src), [true])
  })

  const P = '<!-- wp:paragraph -->\n<p>A</p>\n<!-- /wp:paragraph -->'
  const group = inner => `<!-- wp:group -->\n<div class="wp-block-group">${inner}</div>\n<!-- /wp:group -->`
  const column = inner => `<!-- wp:column -->\n<div class="wp-block-column">${inner}</div>\n<!-- /wp:column -->`
  const columns = inner => `<!-- wp:columns -->\n<div class="wp-block-columns">${column(inner)}</div>\n<!-- /wp:columns -->`

  test('a group whose blocks Quill models is left alone', () => {
    assert.deepEqual(decide(group(P)), [false])
  })

  test('a group Quill cannot open is wrapped whole', () => {
    assert.deepEqual(decide(group('')), [true])
    assert.deepEqual(decide(group('<!-- wp:calendar /-->')), [true])
  })

  test('columns holding a group that opens are left alone', () => {
    assert.deepEqual(decide(columns(group(P))), [false])
  })

  test('columns holding a group that cannot open are wrapped whole', () => {
    assert.deepEqual(decide(columns(group(''))), [true])
  })

  test('a group holding columns holding a group that cannot open is wrapped whole', () => {
    assert.deepEqual(decide(group(columns(group('')))), [true])
  })

  test('a group holding columns holding a group that opens is left alone', () => {
    assert.deepEqual(decide(group(columns(group(P)))), [false])
  })

  // A nested block with no element of its own (a self-closing dynamic block) has nothing the
  // class-based card can parse, so it would vanish from an open container on load.
  const ARCHIVES = '<!-- wp:archives {"showPostCounts":true} /-->'
  const quote = inner => `<!-- wp:quote -->\n<blockquote class="wp-block-quote">${inner}</blockquote>\n<!-- /wp:quote -->`
  const details = inner => `<!-- wp:details -->\n<details class="wp-block-details"><summary>S</summary>${inner}</details>\n<!-- /wp:details -->`

  test('columns holding a self-closing dynamic block are wrapped whole', () => {
    assert.deepEqual(decide(columns(ARCHIVES)), [true])
    assert.deepEqual(decide(columns(P + '\n\n' + ARCHIVES)), [true])
  })

  test('columns holding a markup-less modeled block are wrapped whole', () => {
    assert.deepEqual(decide(columns('<!-- wp:image /-->')), [true])
  })

  test('a quote or details holding a self-closing dynamic block is wrapped whole', () => {
    assert.deepEqual(decide(quote(ARCHIVES)), [true])
    assert.deepEqual(decide(details('<!-- wp:latest-comments /-->')), [true])
  })

  test('columns holding an unmodeled block that has markup are still left open', () => {
    assert.deepEqual(decide(columns(P + '<!-- wp:spacer --><div class="wp-block-spacer"></div><!-- /wp:spacer -->')), [false])
  })

  test('only the container holding the markup-less block is wrapped among its siblings', () => {
    const slices = blockSourceSlices([columns(P), columns(ARCHIVES), P].join('\n\n'), parse).filter(slice => slice.blockName)
    assert.deepEqual(slices.map(slice => blockNeedsWrapping(slice, doc)), [false, true, false])
  })

  test('only the group that cannot open is wrapped among its siblings', () => {
    const slices = blockSourceSlices([group(P), group(''), P].join('\n\n'), parse).filter(slice => slice.blockName)
    assert.deepEqual(slices.map(slice => blockNeedsWrapping(slice, doc)), [false, true, false])
  })
})

describe('wrapUnsupportedBlocks', () => {
  const { wrapUnsupportedBlocks } = loadTransforms()
  const parse = loadParser().parseBlocks
  const { JSDOM } = require('jsdom')
  const doc = new JSDOM('<body></body>').window.document
  const wrap = src => wrapUnsupportedBlocks(src, parse, doc)

  test('leaves a fully supported post untouched', () => {
    const src = '<!-- wp:paragraph --><p>Hi</p><!-- /wp:paragraph -->'
    assert.equal(wrap(src), src)
  })

  // The fixtures that deliberately hold blocks Quill does not model; every
  // other one is supported end to end and must come through the wrap untouched.
  const HOLDS_UNMODELED = new Set([
    'unsupported-blocks.html', 'group-unsupported-children.html', 'settings-media-text.html', 'settings-spacer.html', 'settings-script-handlers.html', 'freeform-custom-html.html', 'settings-columns-dynamic.html',
    'settings-classic-wrapper.html', 'settings-list-item-blocks.html',
  ])

  test('leaves every fully supported fixture untouched', () => {
    const dir = path.resolve(__dirname, 'fixtures')
    const capture = f => f.endsWith('.html') && !HOLDS_UNMODELED.has(f)
    for (const name of fs.readdirSync(dir).filter(capture)) {
      const src = fs.readFileSync(path.join(dir, name), 'utf8')
      assert.equal(wrap(src), src, name)
    }
  })

  test('each unmodeled block in a mixed fixture is wrapped exactly once', () => {
    const dir = path.resolve(__dirname, 'fixtures')
    const mediaText = wrap(fs.readFileSync(path.join(dir, 'settings-media-text.html'), 'utf8'))
    assert.equal((mediaText.match(/wp-block-quill-unsupported/g) || []).length, 1, 'media & text')
    const spacer = wrap(fs.readFileSync(path.join(dir, 'settings-spacer.html'), 'utf8'))
    assert.equal((spacer.match(/wp-block-quill-unsupported/g) || []).length, 2, 'spacer and calendar')
  })

  test('wraps exactly the eight unsupported blocks in the corpus fixture', () => {
    const src = fs.readFileSync(path.resolve(__dirname, 'fixtures/unsupported-blocks.html'), 'utf8')
    const out = wrap(src)
    assert.equal((out.match(/wp-block-quill-unsupported/g) || []).length, 8)
    assert.match(out, /<p>Opening prose\.<\/p>/)
    assert.match(out, /<p>Closing prose\.<\/p>/)
  })

  test('replaces a shortcode block with a wrapper carrying its source', () => {
    const src = '<!-- wp:shortcode -->[gallery ids="1,2"]<!-- /wp:shortcode -->'
    const out = wrap(src)
    assert.match(out, /class="wp-block-quill-unsupported"/)
    const el = new JSDOM('<body>' + out + '</body>').window.document.querySelector('[data-quill-unsupported-source]')
    assert.equal(el.getAttribute('data-quill-unsupported-source'), src)
    assert.equal(el.getAttribute('data-quill-unsupported-label'), 'Shortcode')
  })

  test('stores quotes and ampersands in the source without corruption', () => {
    const src = '<!-- wp:html --><div data-x="a&amp;b" class="p">&lt;hi&gt;</div><!-- /wp:html -->'
    const out = wrap(src)
    const el = new JSDOM('<body>' + out + '</body>').window.document.querySelector('[data-quill-unsupported-source]')
    assert.equal(el.getAttribute('data-quill-unsupported-source'), src)
  })

  const wrappedSources = out =>
    Array.from(new JSDOM('<body>' + out + '</body>').window.document
      .querySelectorAll('[data-quill-unsupported-source]'))
      .map(el => [el.getAttribute('data-quill-unsupported-label'), el.getAttribute('data-quill-unsupported-source')])

  test('a styled div outside any block becomes a Custom HTML block', () => {
    const div = '<div class="ai-disclosure-box">\n  <p>Portions of this post were written with the help of AI.</p>\n</div>'
    const out = wrap('<!-- wp:paragraph --><p>A</p><!-- /wp:paragraph -->\n\n' + div + '\n\n<!-- wp:footnotes /-->')
    assert.deepEqual(wrappedSources(out)[0], ['Custom HTML', '<!-- wp:html -->\n' + div + '\n<!-- /wp:html -->'])
  })

  test('a bare div wrapping prose is left for the editor to unwrap', () => {
    const src = '<div>\n<p>One.</p>\n<p>Two.</p>\n</div>'
    assert.equal(wrap(src), src)
  })

  test('a styled element inside a bare wrapper is kept, the wrapper is not', () => {
    const out = wrap('<section><p>Prose.</p><aside id="note"><p>Aside.</p></aside></section>')
    assert.deepEqual(wrappedSources(out), [['Custom HTML', '<!-- wp:html -->\n<aside id="note"><p>Aside.</p></aside>\n<!-- /wp:html -->']])
    assert.match(out, /^<section><p>Prose\.<\/p><div class="wp-block-quill-unsupported"/)
  })

  test('an element whose tag carries its meaning is kept even without attributes', () => {
    const out = wrap('<p>Before.</p><iframe></iframe><center>Hi</center>')
    assert.deepEqual(wrappedSources(out).map(([, source]) => source), [
      '<!-- wp:html -->\n<iframe></iframe>\n<!-- /wp:html -->',
      '<!-- wp:html -->\n<center>Hi</center>\n<!-- /wp:html -->',
    ])
    assert.match(out, /^<p>Before\.<\/p>/)
  })

  test('big and strike are inline prose, not Custom HTML', () => {
    const src = 'Some <strike>old</strike> and <big>loud</big> text.'
    assert.equal(wrap(src), src)
  })

  // Not an empty Custom HTML block, and not dropped either (2026-12-09 #15): each half is kept verbatim.
  test('a styled wrapper around blocks is kept as its own opener and closer, byte for byte', () => {
    const src = '<div class="x">\n<!-- wp:paragraph -->\n<p>Inside.</p>\n<!-- /wp:paragraph -->\n</div>'
    assert.deepEqual(wrappedSources(wrap(src)), [['HTML wrapper: start', '<div class="x">'], ['HTML wrapper: end', '</div>']])
  })

  // Kept only in pairs: one half alone would save a stray </div> or an unclosed <div>.
  test('a wrapper whose opener shares a slice with prose is dropped whole, never half kept', () => {
    const P = '<!-- wp:paragraph -->\n<p>Inside.</p>\n<!-- /wp:paragraph -->'
    assert.deepEqual(wrappedSources(wrap('<p>Intro</p><div class="x">\n' + P + '\n</div>')).filter(([l]) => l.startsWith('HTML wrapper')), [])
    assert.deepEqual(wrappedSources(wrap('<div class="x">\n' + P + '\n</div><p>Outro</p>')).filter(([l]) => l.startsWith('HTML wrapper')), [])
    assert.deepEqual(wrappedSources(wrap('</div>\n' + P + '\n<div class="x">')), [])
  })

  test('an opener never closed, or closed by another tag, keeps neither half', () => {
    const P = '<!-- wp:paragraph -->\n<p>Inside.</p>\n<!-- /wp:paragraph -->'
    const wrappers = src => wrappedSources(wrap(src)).filter(([l]) => l.startsWith('HTML wrapper'))
    assert.deepEqual(wrappers('<div class="x">\n' + P), [])
    assert.deepEqual(wrappers('<div class="x">\n' + P + '\n</section>'), [])
    assert.deepEqual(wrappers('<div class="a">\n' + P + '\n</div>\n' + P + '\n<div class="b">\n' + P), [])
    // A stray closer in a classic run elsewhere: the pair alone balances, but the post does not.
    assert.deepEqual(wrappers('<div class="a">\n' + P + '\n</div>\n' + P + '\n<p>Outro</p></div>'), [])
  })

  // A classic run that opens and closes its own div is prose, so it does not spoil a real pair.
  test('a pair beside classic markup that balances its own tags is still kept', () => {
    const P = '<!-- wp:paragraph -->\n<p>Inside.</p>\n<!-- /wp:paragraph -->'
    const out = wrap('<div class="a">\n' + P + '\n</div>\n' + P + '\n<div class="note"><p>Aside.</p></div>')
    assert.deepEqual(wrappedSources(out).filter(([l]) => l.startsWith('HTML wrapper')), [['HTML wrapper: start', '<div class="a">'], ['HTML wrapper: end', '</div>']])
  })

  test('nested wrappers in their own slices are all kept', () => {
    const P = '<!-- wp:paragraph -->\n<p>Inside.</p>\n<!-- /wp:paragraph -->'
    const src = '<div class="a">\n<section class="b">\n' + P + '\n</section>\n</div>'
    assert.deepEqual(wrappedSources(wrap(src)), [['HTML wrapper: start', '<div class="a">\n<section class="b">'], ['HTML wrapper: end', '</section>\n</div>']])
  })

  test('an empty styled div that closes in its own slice is still kept', () => {
    const out = wrap('<p>Before.</p><div id="anchor"></div>')
    assert.deepEqual(wrappedSources(out), [['Custom HTML', '<!-- wp:html -->\n<div id="anchor"></div>\n<!-- /wp:html -->']])
  })

  test('classic prose with inline formatting is untouched', () => {
    const src = 'Loose text with <strong>bold</strong> and <a href="x">a link</a>.\n\n<p class="note">Styled <span style="color:red">prose</span>.</p>\n<ul><li>Item</li></ul>'
    assert.equal(wrap(src), src)
  })

  test('an element with a wp-block class is left to its own parse rule', () => {
    const src = '<div class="ai-disclosure-box wp-block-group"><p>Hi</p></div>'
    assert.equal(wrap(src), src)
  })

  test('a Custom HTML block is labelled Custom HTML', () => {
    assert.equal(wrappedSources(wrap('<!-- wp:html --><div>Hi</div><!-- /wp:html -->'))[0][0], 'Custom HTML')
  })

  const shape = out => {
    const body = new JSDOM('<body>' + out + '</body>').window.document.body
    body.querySelectorAll('.wp-block-quill-unsupported').forEach(el => el.replaceWith(`[${el.getAttribute('data-quill-unsupported-label')}]`))
    return body.innerHTML
  }

  test('freeform elements and unsupported blocks are each wrapped in document order', () => {
    const para = '<!-- wp:paragraph --><p>A</p><!-- /wp:paragraph -->'
    const out = wrap(para + '\n<iframe src="x"></iframe>\n<!-- wp:calendar /-->\n<p>Loose</p><center>Hi</center>')
    assert.deepEqual(wrappedSources(out), [
      ['Custom HTML', '<!-- wp:html -->\n<iframe src="x"></iframe>\n<!-- /wp:html -->'],
      ['Calendar', '<!-- wp:calendar /-->'],
      ['Custom HTML', '<!-- wp:html -->\n<center>Hi</center>\n<!-- /wp:html -->'],
    ])
    assert.equal(shape(out), para + '\n[Custom HTML]\n[Calendar]\n<p>Loose</p>[Custom HTML]')
  })

  test('a kept element nested two bare wrappers deep is lifted out alone', () => {
    const out = wrap('<div><section><p>Prose.</p><nav class="toc"><a href="#a">A</a></nav></section></div>')
    assert.deepEqual(wrappedSources(out), [['Custom HTML', '<!-- wp:html -->\n<nav class="toc"><a href="#a">A</a></nav>\n<!-- /wp:html -->']])
    assert.equal(shape(out), '<div><section><p>Prose.</p>[Custom HTML]</section></div>')
  })

  test('keeps supported blocks in place around a wrapped one', () => {
    const src = '<!-- wp:paragraph --><p>A</p><!-- /wp:paragraph -->' +
                '<!-- wp:calendar /-->' +
                '<!-- wp:paragraph --><p>B</p><!-- /wp:paragraph -->'
    const out = wrap(src)
    assert.ok(out.indexOf('<p>A</p>') < out.indexOf('wp-block-quill-unsupported'))
    assert.ok(out.indexOf('wp-block-quill-unsupported') < out.indexOf('<p>B</p>'))
  })
})

describe('Custom HTML source', () => {
  const { customHTMLBlock, customHTMLSource } = loadTransforms()
  const parse = loadParser().parseBlocks
  const roundTrip = html => customHTMLBlock(customHTMLSource(html), parse).html

  test('a new block is wrapped in bare wp:html delimiters', () => {
    assert.equal(customHTMLSource('<div>x</div>'), '<!-- wp:html -->\n<div>x</div>\n<!-- /wp:html -->')
  })
  test('the inner HTML comes back without the delimiters or their newlines', () => {
    assert.deepEqual(customHTMLBlock('<!-- wp:html -->\n<div>x</div>\n<!-- /wp:html -->', parse), { html: '<div>x</div>', opener: '<!-- wp:html -->' })
  })
  test('nested block delimiters inside the HTML are kept', () => {
    const html = '<div><!-- wp:paragraph --><p>a</p><!-- /wp:paragraph --></div>'
    assert.equal(roundTrip(html), html)
  })
  test('comments, blank lines and edge whitespace survive a round trip', () => {
    const html = '\n\n<!-- note -->\n<p>a</p>  \n'
    assert.equal(roundTrip(html), html)
  })
  test('the opening comment is kept byte for byte', () => {
    const src = '<!-- wp:html {"metadata":{"name":"Disclosure"},"n":33.0} -->\n<p>a</p>\n<!-- /wp:html -->'
    const block = customHTMLBlock(src, parse)
    assert.equal(block.opener, '<!-- wp:html {"metadata":{"name":"Disclosure"},"n":33.0} -->')
    assert.equal(customHTMLSource(block.html, block.opener), src)
  })
  test('a self-closing block reads as empty and is written as a pair', () => {
    const block = customHTMLBlock('<!-- wp:html {"n":1} /-->', parse)
    assert.deepEqual(block, { html: '', opener: '<!-- wp:html {"n":1} -->' })
    assert.equal(customHTMLSource('<p>a</p>', block.opener), '<!-- wp:html {"n":1} -->\n<p>a</p>\n<!-- /wp:html -->')
  })
  test('whitespace around the one block does not count as another block', () => {
    assert.deepEqual(customHTMLBlock('\n\n<!-- wp:html -->\n<p>a</p>\n<!-- /wp:html -->\n', parse), { html: '<p>a</p>', opener: '<!-- wp:html -->' })
  })
  test('an opener with no closer reads to the end', () => {
    assert.deepEqual(customHTMLBlock('<!-- wp:html -->\n<p>a</p>', parse), { html: '<p>a</p>', opener: '<!-- wp:html -->' })
  })
  test('anything but a single Custom HTML block is null', () => {
    assert.equal(customHTMLBlock('<!-- wp:shortcode -->[x]<!-- /wp:shortcode -->', parse), null)
    assert.equal(customHTMLBlock('<!-- wp:html --><p>a</p><!-- /wp:html --><!-- wp:html --><p>b</p><!-- /wp:html -->', parse), null)
    assert.equal(customHTMLBlock('<p>loose</p><!-- wp:html --><p>a</p><!-- /wp:html -->', parse), null)
  })
})

describe('cardLabel', () => {
  const { cardLabel } = loadTransforms()

  test('a custom name follows the block type', () => {
    assert.equal(cardLabel({ metadata: { name: 'Hero' } }, 'Cover'), 'Cover: Hero')
  })

  test('an empty, non-string or missing name falls back to the block type', () => {
    assert.equal(cardLabel({ metadata: { name: '' } }, 'Cover'), 'Cover')
    assert.equal(cardLabel({ metadata: { name: 7 } }, 'Cover'), 'Cover')
    assert.equal(cardLabel(null, 'Cover'), 'Cover')
  })
})

describe('groupLabel', () => {
  const { groupLabel } = loadTransforms()

  test('a custom name follows the layout', () => {
    assert.equal(groupLabel({ metadata: { name: 'Hero' } }), 'Group: Hero')
    assert.equal(groupLabel({ metadata: { name: 'Nav' }, layout: { type: 'flex' } }), 'Row: Nav')
  })

  test('an empty custom name falls back to the layout', () => {
    assert.equal(groupLabel({ metadata: { name: '' }, layout: { type: 'grid' } }), 'Grid')
  })

  test('a flex layout without a vertical orientation is a Row', () => {
    assert.equal(groupLabel({ layout: { type: 'flex', flexWrap: 'nowrap' } }), 'Row')
    assert.equal(groupLabel({ layout: { type: 'flex', orientation: 'horizontal' } }), 'Row')
  })

  test('a vertical flex layout is a Stack', () => {
    assert.equal(groupLabel({ layout: { type: 'flex', orientation: 'vertical' } }), 'Stack')
  })

  test('anything else is a Group', () => {
    assert.equal(groupLabel({ layout: { type: 'constrained' } }), 'Group')
    assert.equal(groupLabel(null), 'Group')
  })
})

describe('groupFullySupported', () => {
  const { groupFullySupported } = loadTransforms()
  const parse = loadParser().parseBlocks
  const { JSDOM } = require('jsdom')
  const doc = new JSDOM('<body></body>').window.document
  const P = '<!-- wp:paragraph -->\n<p>A</p>\n<!-- /wp:paragraph -->'
  const H = '<!-- wp:heading -->\n<h2 class="wp-block-heading">H</h2>\n<!-- /wp:heading -->'
  const group = (inner, tag = 'div', attrs = '') =>
    `<!-- wp:group ${attrs}-->\n<${tag} class="wp-block-group">${inner}</${tag}>\n<!-- /wp:group -->`
  const supported = src => groupFullySupported(parse(src).find(b => b.blockName), doc)

  test('a group of a paragraph and a heading is supported', () => {
    assert.equal(supported(group(P + '\n\n' + H)), true)
  })

  test('a group in a group is supported', () => {
    assert.equal(supported(group(P + '\n\n' + group(P, 'section', '{"tagName":"section"} '))), true)
  })

  test('a group holding a spacer is not', () => {
    assert.equal(supported(group('<!-- wp:spacer -->\n<div style="height:8px" aria-hidden="true" class="wp-block-spacer"></div>\n<!-- /wp:spacer -->')), false)
  })

  test('a group holding a group holding a spacer is not', () => {
    assert.equal(supported(group(group('<!-- wp:spacer -->\n<div class="wp-block-spacer"></div>\n<!-- /wp:spacer -->'))), false)
  })

  test('an empty group is not', () => {
    assert.equal(supported(group('')), false)
  })

  test('an old inner-container group is not', () => {
    assert.equal(supported(group(`<div class="wp-block-group__inner-container">${P}</div>`)), false)
  })

  test('a nav group is not', () => {
    assert.equal(supported(group(P, 'nav', '{"tagName":"nav"} ')), false)
  })

  test('a group holding a modeled block that saves no markup is not', () => {
    assert.equal(supported(group(P + '\n\n<!-- wp:image /-->')), false)
  })

  test('a group holding a column that holds a markup-less image is not', () => {
    const columns = '<!-- wp:columns -->\n<div class="wp-block-columns"><!-- wp:column -->\n<div class="wp-block-column"><!-- wp:image /--></div>\n<!-- /wp:column --></div>\n<!-- /wp:columns -->'
    assert.equal(supported(group(columns)), false)
  })

  test('stray text inside the wrapper is not supported, before, between or after the blocks', () => {
    assert.equal(supported(group('Stray' + P)), false)
    assert.equal(supported(group(P + 'Stray' + H)), false)
    assert.equal(supported(group(P + 'Stray')), false)
  })

  test('a stray element inside the wrapper is not supported', () => {
    assert.equal(supported(group(P + '<span>stray</span>' + H)), false)
  })

  test('a wrapper with a script handler is not supported, since the carrier would drop it', () => {
    assert.equal(supported(`<!-- wp:group -->\n<div class="wp-block-group" onclick="go()">${P}</div>\n<!-- /wp:group -->`), false)
  })

  test('a tagName the element does not match is not supported', () => {
    assert.equal(supported(group(P, 'div', '{"tagName":"div"} ')), false)
    assert.equal(supported(group(P, 'div', '{"tagName":"section"} ')), false)
    assert.equal(supported(group(P, 'section')), false)
  })

  test('text outside the wrapper element is not supported', () => {
    assert.equal(supported(`<!-- wp:group -->\nStray<div class="wp-block-group">${P}</div>\n<!-- /wp:group -->`), false)
  })
})

describe('countBlockNames and unrepresentedBlockNames', () => {
  const { unrepresentedBlockNames, countBlockNames } = loadTransforms()
  const parse = loadParser().parseBlocks
  const counts = src => countBlockNames(parse(src))

  test('counts every block in the tree, not just the top level', () => {
    const src = '<!-- wp:quote --><blockquote><!-- wp:heading --><h4>H</h4><!-- /wp:heading -->' +
                '<!-- wp:paragraph --><p>P</p><!-- /wp:paragraph --></blockquote><!-- /wp:quote -->'
    assert.deepEqual([...counts(src).entries()].sort(), [['heading', 1], ['paragraph', 1], ['quote', 1]])
  })

  test('counts two blocks with the same name separately', () => {
    const src = '<!-- wp:html --><p>a</p><!-- /wp:html --><!-- wp:html --><p>b</p><!-- /wp:html -->'
    assert.equal(counts(src).get('html'), 2)
  })

  test('freeform content is not a block', () => {
    assert.equal(counts('<p>Classic</p>').size, 0)
  })

  test('the core prefix is stripped and a third-party namespace is kept', () => {
    const src = '<!-- wp:calendar /--><!-- wp:acme/widget /-->'
    assert.deepEqual([...counts(src).keys()].sort(), ['acme/widget', 'calendar'])
  })

  test('reports nothing when every block is accounted for', () => {
    const expected = new Map([['heading', 1], ['calendar', 1]])
    assert.deepEqual(unrepresentedBlockNames(expected, new Map([['heading', 1], ['calendar', 1]])), [])
  })

  test('reports a block the document does not hold', () => {
    const expected = new Map([['heading', 1], ['calendar', 1]])
    assert.deepEqual(unrepresentedBlockNames(expected, new Map([['heading', 1]])), ['calendar'])
  })

  // The whole point of counting: one surviving copy used to cover for the other.
  test('reports a name the document holds fewer of than the source', () => {
    assert.deepEqual(unrepresentedBlockNames(new Map([['html', 2]]), new Map([['html', 1]])), ['html'])
  })

  test('a document holding more than the source is not a loss', () => {
    assert.deepEqual(unrepresentedBlockNames(new Map([['html', 1]]), new Map([['html', 2]])), [])
  })
})
