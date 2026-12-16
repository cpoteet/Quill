#!/usr/bin/env node
'use strict'

// Generates the homepage's live demo, site/demo/, from three sources:
//   video/demo/          the demo's own page, styles and scripts, and fonts/ (stand-ins for Apple's fonts)
//   video/               the stage's window (#window in index.html), stage.css, symbols/, photos/, story.js, photos.js, stills.js
//   Sources/QuillKit/Resources/   the real editor.html and the scripts it loads
// Every generated page gets a Content-Security-Policy <meta> straight after its charset, so nothing the
// visitor pastes or types can reach another host. The editor's page also gets a color-scheme <meta>
// (COLOR_SCHEME, below). site/demo/ is committed and never edited by hand;
// Scripts/test-live-demo-build.js fails when it is stale. Design: docs/superpowers/plans/2026-12-07-live-demo.md
//
//   node Scripts/build-live-demo.js [outDir]     (default site/demo)

const fs = require('fs')
const path = require('path')
const { JSDOM } = require('jsdom')

const ROOT = path.resolve(__dirname, '..')
const VIDEO = path.join(ROOT, 'video')
const DEMO = path.join(VIDEO, 'demo')
const RESOURCES = path.join(ROOT, 'Sources/QuillKit/Resources')

const CSP_EDITOR = "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; connect-src blob: data:; media-src 'self' data: blob:; frame-src 'none'; object-src 'none'; form-action 'none'; base-uri 'none'"
const CSP_WINDOW = CSP_EDITOR.replace("frame-src 'none'", "frame-src 'self'")

// The demo's own sources, copied as they are once each exists.
const DEMO_FILES = ['demo.css', 'demo.js', 'demo-model.js', 'outline-model.js', 'outline-panel.js']
// The stage's files the window needs, copied verbatim.
const STAGE_FILES = ['stage.css', 'story.js', 'photos.js', 'stills.js']
// editor.html and every script it loads.
const EDITOR_SCRIPTS = ['tiptap-bundle.js', 'marked-bundle.js', 'editor-transforms.js', 'block-parser.js', 'block-descriptors.js',
  'block-settings.js', 'block-move.js', 'outline.js', 'block-grip.js', 'change-bars.js', 'click-seat.js']
// Parts of the stage's window that only the video uses.
const STAGE_ONLY = ['#media-preview', '#btn-back', '#upload-pill', '#drag-ghost', '#pointer']

const CHARSET = '<meta charset="utf-8">'
// The demo's editor has its own dark styles, but editor.html, which the app also loads, doesn't declare them.
// Safari's Adaptive Dark Mode (27.3) leaves pages that declare them alone, and doesn't say whether a page's
// declaration covers its iframes, so the editor gets its own. It also makes its scrollbar follow Dark.
const COLOR_SCHEME = '<meta name="color-scheme" content="light dark">'

// The page with its CSP, and then any other tags, on their own lines straight after the charset.
function withCSP(html, csp, name, ...tags) {
  const at = html.indexOf(CHARSET)
  if (at < 0 || html.indexOf(CHARSET, at + 1) >= 0) throw new Error(`${name}: expected exactly one ${CHARSET}`)
  const lineStart = html.lastIndexOf('\n', at) + 1
  const indent = html.slice(lineStart, at)
  const end = at + CHARSET.length
  const added = [`<meta http-equiv="Content-Security-Policy" content="${csp}">`, ...tags]
  return html.slice(0, end) + added.map(tag => `\n${indent}${tag}`).join('') + html.slice(end)
}

// The stage's #window with the video-only parts removed and the demo's slots added.
function demoWindow() {
  const { document } = new JSDOM(fs.readFileSync(path.join(VIDEO, 'index.html'), 'utf8')).window
  const win = document.getElementById('window')
  if (!win) throw new Error('video/index.html has no #window')
  for (const sel of STAGE_ONLY) {
    const el = win.querySelector(sel)
    if (!el) throw new Error(`video/index.html: ${sel} not found in #window`)
    el.remove()
  }
  win.querySelector('#editor-frame').setAttribute('src', 'editor/editor.html')

  const pages = document.createElement('div')
  pages.className = 'side-list'
  pages.dataset.list = 'pages'
  win.querySelector('.side-list[data-list="posts"]').after(pages)

  const masthead = document.createElement('section')
  masthead.id = 'masthead-view'
  win.querySelector('#content').append(masthead)

  const outline = document.createElement('div')
  outline.id = 'outline-panel'
  outline.className = 'panel'
  win.querySelector('#inspector').append(outline)

  return win.outerHTML
}

function copy(from, to) {
  fs.mkdirSync(path.dirname(to), { recursive: true })
  fs.copyFileSync(from, to)
}

function build(outDir) {
  const out = path.resolve(outDir)
  fs.rmSync(out, { recursive: true, force: true })
  fs.mkdirSync(out, { recursive: true })
  const written = []
  const write = (rel, data) => {
    fs.mkdirSync(path.dirname(path.join(out, rel)), { recursive: true })
    fs.writeFileSync(path.join(out, rel), data)
    written.push(rel)
  }
  const copyIn = (from, rel) => {
    copy(from, path.join(out, rel))
    written.push(rel)
  }

  const template = fs.readFileSync(path.join(DEMO, 'window.html'), 'utf8')
  const marker = '<!-- #window -->'
  if (template.split(marker).length !== 2) throw new Error(`video/demo/window.html: expected one ${marker}`)
  write('window.html', withCSP(template.replace(marker, demoWindow()), CSP_WINDOW, 'window.html'))

  for (const name of DEMO_FILES) {
    if (fs.existsSync(path.join(DEMO, name))) copyIn(path.join(DEMO, name), name)
  }
  for (const name of STAGE_FILES) copyIn(path.join(VIDEO, name), name)
  for (const name of fs.readdirSync(path.join(DEMO, 'fonts')).sort()) copyIn(path.join(DEMO, 'fonts', name), `fonts/${name}`)
  for (const name of fs.readdirSync(path.join(VIDEO, 'symbols')).filter(n => n.endsWith('.svg')).sort()) {
    copyIn(path.join(VIDEO, 'symbols', name), `symbols/${name}`)
  }
  for (const name of fs.readdirSync(path.join(VIDEO, 'photos')).filter(n => n.endsWith('.webp')).sort()) {
    copyIn(path.join(VIDEO, 'photos', name), `photos/${name}`)
  }

  write('editor/editor.html', withCSP(fs.readFileSync(path.join(RESOURCES, 'editor.html'), 'utf8'), CSP_EDITOR, 'editor.html', COLOR_SCHEME))
  for (const name of EDITOR_SCRIPTS) copyIn(path.join(RESOURCES, name), `editor/${name}`)

  return written.sort()
}

module.exports = { build, CSP_EDITOR, CSP_WINDOW }

if (require.main === module) {
  const outDir = process.argv[2] || path.join(ROOT, 'site/demo')
  const files = build(outDir)
  console.log(`Wrote ${files.length} files to ${path.relative(process.cwd(), path.resolve(outDir)) || '.'}`)
}
