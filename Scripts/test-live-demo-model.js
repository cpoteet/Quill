'use strict'

// DemoModel (video/demo/demo-model.js): the homepage live demo's state, without a DOM. Its lists,
// Continue Writing leads, publishing and AI availability follow Quill's own rules (Masthead.leads,
// openFromMasthead, PostEditorView's publish button and toasts), so the demo behaves as the app does.

const { test } = require('node:test')
const assert = require('node:assert/strict')

const Story = require('../video/story.js')
const DemoModel = require('../video/demo/demo-model.js')

const fresh = () => DemoModel.createState(Story)

test('createState lists 6 posts, 4 pages, 3 drafts in story order, with tree-line open in posts', () => {
  const s = fresh()
  assert.deepEqual(s.lists.posts, Story.posts.map(p => p.key))
  assert.deepEqual(s.lists.pages, Story.pages.map(p => p.key))
  assert.deepEqual(s.lists.drafts, Story.drafts.map(p => p.key))
  assert.equal(s.lists.posts.length, 6)
  assert.equal(s.lists.pages.length, 4)
  assert.equal(s.lists.drafts.length, 3)
  assert.equal(s.tab, 'posts')
  assert.equal(s.opened.posts, 'tree-line')
  assert.equal(s.openKey, 'tree-line')
  assert.equal(s.items['tree-line'].list, 'posts')
  assert.equal(s.items['winter-gear'].list, 'drafts')
  assert.deepEqual(s.items['about'].saved, { html: s.items['about'].html, footnotes: s.items['about'].footnotes })
})

test('leads for drafts', () => {
  const leads = DemoModel.leads(fresh(), 'drafts')
  assert.deepEqual(leads.map(l => l.key), ['winter-gear', 'workshop-dates', 'ridge-dusk'])
  assert.equal(leads[0].detail, 'Post draft · on this Mac · edited 2 hours ago')
})

test('leads for pages', () => {
  const leads = DemoModel.leads(fresh(), 'pages')
  assert.deepEqual(leads.map(l => l.key), ['workshop-dates', 'gear-list'])
  assert.deepEqual(leads.map(l => l.detail), ['Page draft · on this Mac · edited yesterday', 'Draft · edited 3 days ago'])
})

test('leads for posts', () => {
  assert.deepEqual(DemoModel.leads(fresh(), 'posts').map(l => l.key), ['tree-line', 'winter-gear', 'workshop-dates'])
})

test('leads for media are none', () => {
  assert.deepEqual(DemoModel.leads(fresh(), 'media'), [])
})

test('a stashed published page leads pages', () => {
  const s = DemoModel.stash(fresh(), 'about', { html: '<!-- wp:paragraph -->\n<p>Changed.</p>\n<!-- /wp:paragraph -->', footnotes: '[]' })
  assert.deepEqual(DemoModel.leads(s, 'pages')[0], { key: 'about', detail: 'Published · unsaved changes on this Mac' })
})

test('stashing unchanged content clears the stash', () => {
  const s0 = fresh()
  const s1 = DemoModel.stash(s0, 'about', { html: 'x', footnotes: '[]' })
  const s2 = DemoModel.stash(s1, 'about', s0.items.about.saved)
  assert.equal(s2.stash.about, undefined)
})

test('open from a masthead row switches tab', () => {
  const s = DemoModel.open(DemoModel.showTab(fresh(), 'drafts'), 'gear-list')
  assert.equal(s.tab, 'pages')
  assert.equal(s.opened.pages, 'gear-list')
  assert.equal(s.openKey, 'gear-list')
})

test('showTab opens the tab\'s last opened item, or nothing', () => {
  const s = DemoModel.showTab(fresh(), 'pages')
  assert.equal(s.tab, 'pages')
  assert.equal(s.openKey, null)
  assert.equal(DemoModel.showTab(s, 'posts').openKey, 'tree-line')
  assert.equal(DemoModel.showTab(s, 'media').openKey, null)
})

// Publishing (PostEditorView.publishButtonTitle, publishButtonIcon, toastMessage and the local-draft save). The toast is
// the plain message Quill shows when the save finishes on the open post; it names the post only after a switch away.

test('publishButton covers the five states', () => {
  const s = fresh()
  const button = (key, status) => DemoModel.publishButton(s.items[key], status)
  assert.deepEqual(button('winter-gear', 'draft'), { title: 'Save to WordPress', icon: 'publish-draft' })
  assert.deepEqual(button('tree-line', 'draft'), { title: 'Save Draft', icon: 'publish-draft' })
  assert.deepEqual(button('about', 'draft'), { title: 'Switch to Draft', icon: 'publish-draft' })
  assert.deepEqual(button('tree-line', 'publish'), { title: 'Publish', icon: 'publish' })
  assert.deepEqual(button('about', 'publish'), { title: 'Update', icon: 'publish-update' })
})

test('saving a local post moves it to posts', () => {
  const { state: s, toast } = DemoModel.save(DemoModel.open(fresh(), 'winter-gear'), 'winter-gear', 'draft')
  assert.ok(!s.lists.drafts.includes('winter-gear'))
  assert.equal(s.lists.posts[0], 'winter-gear')
  assert.equal(s.items['winter-gear'].status, 'draft')
  assert.equal(s.items['winter-gear'].list, 'posts')
  assert.equal(s.items['winter-gear'].meta, 'Oct 9, 2026 · Draft')
  assert.equal(toast, 'Saved to WordPress')
  assert.equal(s.tab, 'posts')
  assert.equal(s.openKey, 'winter-gear')
  assert.equal(s.opened.posts, 'winter-gear')
  assert.equal(s.opened.drafts, null)
})

test('saving a local page moves it to pages', () => {
  const { state: s } = DemoModel.save(fresh(), 'workshop-dates', 'draft')
  assert.equal(s.lists.pages[0], 'workshop-dates')
  assert.equal(s.tab, 'pages')
})

test('publishing the trip post', () => {
  const first = DemoModel.save(fresh(), 'tree-line', 'publish')
  assert.equal(first.state.items['tree-line'].status, 'publish')
  assert.equal(first.state.items['tree-line'].meta, 'Oct 9, 2026 · Published')
  assert.equal(first.toast, 'Published')
  assert.equal(DemoModel.save(first.state, 'tree-line', 'publish').toast, 'Updated')
})

test('switching a published post to draft', () => {
  assert.equal(DemoModel.save(fresh(), 'about', 'draft').toast, 'Draft saved')
})

test('a save makes the stashed content the saved content', () => {
  const edited = { html: '<!-- wp:paragraph -->\n<p>New.</p>\n<!-- /wp:paragraph -->', footnotes: '[]' }
  const { state: s } = DemoModel.save(DemoModel.stash(fresh(), 'about', edited), 'about', 'publish')
  assert.deepEqual(s.items.about.saved, edited)
  assert.equal(s.stash.about, undefined)
})

test('saving locally keeps the draft where it is', () => {
  const edited = { html: '<!-- wp:paragraph -->\n<p>New.</p>\n<!-- /wp:paragraph -->', footnotes: '[]' }
  const { state: s, toast } = DemoModel.saveLocally(DemoModel.stash(fresh(), 'ridge-dusk', edited), 'ridge-dusk')
  assert.equal(toast, 'Saved locally')
  assert.deepEqual(s.items['ridge-dusk'].saved, edited)
  assert.equal(s.stash['ridge-dusk'], undefined)
  assert.ok(s.lists.drafts.includes('ridge-dusk'))
})

test('inspector holds one pane', () => {
  let s = fresh()
  assert.equal(s.inspector, null)
  s = DemoModel.toggleInspector(s, 'settings')
  s = DemoModel.toggleInspector(s, 'outline')
  assert.equal(s.inspector, 'outline')
  assert.equal(DemoModel.toggleInspector(s, 'outline').inspector, null)
})

test('leaving the Media tab closes the media inspector', () => {
  const s = DemoModel.toggleInspector(DemoModel.showTab(fresh(), 'media'), 'media')
  assert.equal(s.inspector, 'media')
  assert.equal(DemoModel.showTab(s, 'posts').inspector, null)
})

// Evaluate and Make Shorter replay Claude's recorded output (Story.ai), on the trip post only.

test('aiEnabled is the trip post only', () => {
  assert.equal(DemoModel.aiEnabled(Story, 'tree-line'), true)
  for (const key of ['packing-light', 'about', 'winter-gear']) assert.equal(DemoModel.aiEnabled(Story, key), false)
})

test('shorter only on the untouched paragraph', () => {
  const source = Story.ai.shorter.source
  assert.equal(DemoModel.shorterAvailable(Story, 'tree-line', source), true)
  assert.equal(DemoModel.shorterAvailable(Story, 'tree-line', `  ${source.replace(/ /g, '\n ')} `), true)
  assert.equal(DemoModel.shorterAvailable(Story, 'tree-line', source.replace('sunrise', 'dawn')), false)
  assert.equal(DemoModel.shorterAvailable(Story, 'about', source), false)
})

test('the recorded evaluation stays on the trip post', () => {
  const s = DemoModel.toggleInspector(fresh(), 'evaluate')
  assert.equal(DemoModel.open(s, 'packing-light').inspector, null)
  assert.equal(DemoModel.showTab(s, 'pages').inspector, null)
  assert.equal(DemoModel.open(DemoModel.open(s, 'tree-line'), 'tree-line').inspector, 'evaluate')
  // Post Settings and the Outline belong to any post, so they follow.
  assert.equal(DemoModel.open(DemoModel.toggleInspector(fresh(), 'outline'), 'packing-light').inspector, 'outline')
})
