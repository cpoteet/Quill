'use strict'

// OutlineModel (video/demo/outline-model.js), the live demo's port of OutlineGeometry
// (Sources/QuillKit/Views/Editor/OutlineModel.swift). Every test is a port of one in
// Tests/QuillTests/OutlineModelTests.swift, with the same name, inputs and expected values; tests of
// Swift-only API (decoding, VoiceOver, announcements, focus requests, AppKit drawing) are left out.
// The last test checks outline-panel.js's glyph shapes against the editor grip's, as the Swift suite
// checks OutlinePanel's.

const { test } = require('node:test')
const assert = require('node:assert/strict')
const fs = require('fs')
const path = require('path')

const G = require('../video/demo/outline-model.js')
const { glyphShapes } = require('../video/demo/outline-panel.js')

// Fixtures: a snapshot is the editor's outlineChanged message.

const marker = (value, label, kind = 'text') => ({ kind, value, label })
const p = (index, text) => ({ index, marker: marker('¶', 'Paragraph'), text })
const h = (index, text, level, end) => ({ index, marker: marker(`h${level}`, `Heading ${level}`), text, level, sectionEnd: end })
const glyph = (index, value, label, text = '') => ({ index, marker: marker(value, label, 'glyph'), text })
const snapshot = (blocks, { count, rev = 1, moved = null, removed = null, inserted = null } = {}) =>
  ({ rev, snapshot: { movableCount: count ?? blocks.length, blocks }, moved, removed, inserted })

// Intro (0), H2 A (1), a (2), H3 A1 (3), a1 (4), H2 B (5), b (6), Accordion (7), H2 C (8), c (9).
const post = (rev = 1) => snapshot([
  p(0, 'Intro'),
  h(1, 'A', 2, 5), p(2, 'a'),
  h(3, 'A1', 3, 5), p(4, 'a1'),
  h(5, 'B', 2, 8), p(6, 'b'), glyph(7, 'accordion', 'Accordion', 'One'),
  h(8, 'C', 2, 10), p(9, 'c'),
], { rev })

const rows = s => G.rows(s, [])
const row = (title, s) => rows(s).find(r => r.title === title)
const idOf = (list, title) => list.find(r => r.title === title).id
const ids = list => list.map(r => r.id)
const max = list => Math.max(...ids(list))
const tuple = (t, keys = ['rev', 'from', 'to', 'gap']) => t && keys.map(k => t[k])

// Row identity

test('rowIDsSurviveATextEdit', () => {
  const before = rows(post())
  const blocks = post().snapshot.blocks.slice()
  blocks[4] = p(4, 'a1 edited')
  const after = G.rows(snapshot(blocks, { rev: 2 }), before)
  assert.deepEqual(ids(after), ids(before))
  assert.equal(after[4].title, 'a1 edited')
})

test('rowIDsAfterAMoveFollowTheirRows', () => {
  const before = rows(post())
  // A's section (1..<5) dropped at gap 8, after B and its Accordion.
  const moved = snapshot([
    p(0, 'Intro'),
    h(1, 'B', 2, 4), p(2, 'b'), glyph(3, 'accordion', 'Accordion', 'One'),
    h(4, 'A', 2, 8), p(5, 'a'), h(6, 'A1', 3, 8), p(7, 'a1'),
    h(8, 'C', 2, 10), p(9, 'c'),
  ], { rev: 2, moved: { from: 1, to: 5, newFrom: 4 } })
  const after = G.rows(moved, before)
  for (const title of ['Intro', 'A', 'a', 'A1', 'a1', 'B', 'b', 'One', 'C', 'c']) {
    assert.equal(idOf(after, title), idOf(before, title), title)
  }
})

test('swappingSameShapedSectionsKeepsIdentity', () => {
  const before = G.rows(snapshot([h(0, 'X', 2, 2), p(1, 'x'), h(2, 'Y', 2, 4), p(3, 'y')]), [])
  const after = G.rows(snapshot([h(0, 'Y', 2, 2), p(1, 'y'), h(2, 'X', 2, 4), p(3, 'x')],
    { rev: 2, moved: { from: 0, to: 2, newFrom: 2 } }), before)
  assert.equal(after.find(r => r.topIndex === 2).id, before.find(r => r.title === 'X').id)
  assert.equal(after.find(r => r.topIndex === 0).id, before.find(r => r.title === 'Y').id)
})

test('undoingASwapOfSameShapedSectionsKeepsEachRowOnItsBlock', () => {
  // An undo carries no `moved`, and both sections are (H2, paragraph): position alone would
  // hand X's ID to Y, and the selection would move to the other heading.
  const before = G.rows(snapshot([h(0, 'Y', 2, 2), p(1, 'y'), h(2, 'X', 2, 4), p(3, 'x')]), [])
  const after = G.rows(snapshot([h(0, 'X', 2, 2), p(1, 'x'), h(2, 'Y', 2, 4), p(3, 'y')], { rev: 2 }), before)
  for (const title of ['X', 'x', 'Y', 'y']) assert.equal(idOf(after, title), idOf(before, title), title)
})

test('swappingSameTitledSectionsKeepsTheMovedRowsID', () => {
  // Two sections that read the same: only `moved` can tell them apart.
  const same = snapshot([h(0, 'Features', 2, 2), p(1, 'same'), h(2, 'Features', 2, 4), p(3, 'same')])
  const before = G.rows(same, [])
  const after = G.rows(snapshot(same.snapshot.blocks, { rev: 2, moved: { from: 2, to: 4, newFrom: 0 } }), before)
  assert.deepEqual(ids(after), [before[2].id, before[3].id, before[0].id, before[1].id])
})

test('indexAfterMoveMapsInsideAndOutsideTheRange', () => {
  const m = { from: 1, to: 3, newFrom: 4 }
  // New order [0, 3, 4, 5, 1, 2, 6].
  assert.deepEqual([0, 1, 2, 3, 4, 5, 6].map(i => G.indexAfterMove(i, m)), [0, 4, 5, 1, 2, 3, 6])
  const up = { from: 4, to: 6, newFrom: 1 }
  // New order [0, 4, 5, 1, 2, 3, 6].
  assert.deepEqual([0, 1, 2, 3, 4, 5, 6].map(i => G.indexAfterMove(i, up)), [0, 3, 4, 5, 1, 2, 6])
})

test('noMoveAndAChangedStructureMatchesByTitle', () => {
  const before = rows(post())
  // A paragraph added at the top shifts every block down by one.
  const added = snapshot([p(0, 'New'), ...post().snapshot.blocks.map(b =>
    ({ ...b, index: b.index + 1, ...(b.sectionEnd != null ? { sectionEnd: b.sectionEnd + 1 } : {}) }))], { rev: 2 })
  const after = G.rows(added, before)
  assert.deepEqual(ids(after.slice(1)), ids(before))
  assert.ok(after[0].id > max(before))
})

test('repeatedRowsEachKeepTheirOwnIDWhenMatchedByTitle', () => {
  // Two separators read the same (kind, level, title): each previous row is taken once, so
  // they keep two IDs in order rather than both taking the first, a duplicate List ID.
  const sep = index => ({ index, marker: marker('—', 'Separator'), text: '' })
  const before = rows(snapshot([sep(0), sep(1), p(2, 'x')]))
  const added = snapshot([p(0, 'New'), sep(1), sep(2), p(3, 'x')], { rev: 2 })
  const after = G.rows(added, before)
  assert.deepEqual(ids(after.slice(1)), ids(before))
  assert.equal(new Set(ids(after)).size, after.length)
})

test('freshIDsAreAboveEveryPreviousID', () => {
  const before = rows(post())
  const grown = snapshot([...post().snapshot.blocks, h(10, 'D', 2, 11)], { rev: 2 })
  const after = G.rows(grown, before)
  assert.ok(after[after.length - 1].id > max(before))
  assert.equal(new Set(ids(after)).size, after.length)
})

test('rowsCarryMarkerLevelAndSectionEnd', () => {
  const r = rows(post())
  assert.deepEqual(r.map(x => x.topIndex), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
  assert.deepEqual(r[1].marker, marker('h2', 'Heading 2'))
  assert.equal(r[1].level, 2)
  assert.equal(r[1].sectionEnd, 5)
  assert.equal(r[2].sectionEnd, null)
  assert.deepEqual(r[7].marker, marker('accordion', 'Accordion', 'glyph'))
})

// ⌘ section tint

test('aSelectedH2TintsItselfThroughTheRowBeforeTheNextH2', () => {
  const s = post()
  const r = rows(s)
  assert.deepEqual(G.sectionRowIDs(row('A', s), r), new Set(ids(r.slice(1, 5))))
  // B's section runs through the Accordion, stopping before C.
  assert.deepEqual(G.sectionRowIDs(row('B', s), r), new Set(ids(r.slice(5, 8))))
})

test('anH3TintsOnlyItsOwnSection', () => {
  const s = post()
  const r = rows(s)
  assert.deepEqual(G.sectionRowIDs(row('A1', s), r), new Set(ids(r.slice(3, 5))))
})

test('aParagraphRowHasNoSection', () => {
  const s = post()
  assert.equal(G.sectionRowIDs(row('b', s), rows(s)).size, 0)
  assert.equal(G.sectionRowIDs(row('One', s), rows(s)).size, 0)
})

// Drag

test('aHeadingDraggedWithCommandMovesItsSection', () => {
  const s = post(4)
  const r = rows(s)
  const b = row('B', s)
  // Dropped above A's row (offset 1), a gap the old Headings rule allowed; and above A1
  // (offset 3), one it refused: an H2 landing before an H3.
  assert.deepEqual(tuple(G.dragMove(b, 1, true, r, s)), [4, 5, 8, 1])
  assert.deepEqual(tuple(G.dragMove(b, 3, true, r, s)), [4, 5, 8, 3])
  // Below the last row: the end of the post.
  assert.deepEqual(tuple(G.dragMove(b, r.length, true, r, s), ['from', 'to', 'gap']), [5, 8, 10])
})

test('aHeadingDraggedWithoutCommandMovesAlone', () => {
  const s = post()
  assert.deepEqual(tuple(G.dragMove(row('B', s), 1, false, rows(s), s), ['from', 'to', 'gap']), [5, 6, 1])
})

test('aParagraphDraggedWithCommandIsABlockMove', () => {
  const s = post()
  assert.deepEqual(tuple(G.dragMove(row('b', s), 0, true, rows(s), s), ['from', 'to', 'gap']), [6, 7, 0])
})

test('aDropBelowTheLastRowGoesPastTheUnlistedGeneratedParagraph', () => {
  // A paragraph and a final table: the generated paragraph at 2 is not a row, so the rows
  // end before movableCount. Below the last row is the post's end, gap 3, not gap 2.
  const s = snapshot([p(0, 'A'), glyph(1, 'table', 'Table', 'a')], { count: 3 })
  const r = rows(s)
  assert.equal(G.blockDropGap(r.length, r, s.snapshot.movableCount), 3)
  assert.deepEqual(tuple(G.dragMove(r[0], r.length, false, r, s), ['from', 'to', 'gap']), [0, 1, 3])
  assert.equal(G.dragMove(r[0], 1, false, r, s), null, 'just below itself')
})

test('aDropOnItsOwnRangeIsNil', () => {
  const s = post()
  const r = rows(s)
  const b = row('B', s)
  for (const destination of [5, 6, 7, 8]) assert.equal(G.dragMove(b, destination, true, r, s), null, `section, ${destination}`)
  for (const destination of [5, 6]) assert.equal(G.dragMove(b, destination, false, r, s), null, `heading alone, ${destination}`)
})

// Keyboard section moves (⇧⌃⌘↑/↓)

test('sectionMoveTargetGoesToTheNearestSectionBoundary', () => {
  const s = post(3)
  const b = row('B', s)
  assert.deepEqual(tuple(G.sectionMoveTarget(b, s, true)), [3, 5, 8, 1])
  // C starts at B's own end, a no-op; the next boundary is the end of the post.
  assert.deepEqual(tuple(G.sectionMoveTarget(b, s, false)), [3, 5, 8, 10])
})

test('sectionMoveTargetIsNilAtTheEdges', () => {
  const s = post()
  assert.equal(G.sectionMoveTarget(row('A', s), s, true), null)
  assert.equal(G.sectionMoveTarget(row('C', s), s, false), null)
})

test('anH3SectionCrossesIntoTheNextSection', () => {
  const s = post()
  const a1 = row('A1', s)
  // B has no H3, so A1's next boundary down is before C.
  assert.deepEqual(tuple(G.sectionMoveTarget(a1, s, false), ['from', 'to', 'gap']), [3, 5, 8])
  assert.deepEqual(tuple(G.sectionMoveTarget(a1, s, true), ['from', 'to', 'gap']), [3, 5, 1])
})

test('sectionMoveTargetIsNilForANonHeading', () => {
  const s = post()
  assert.equal(G.sectionMoveTarget(row('b', s), s, true), null)
  assert.equal(G.sectionMoveTarget(row('One', s), s, false), null)
})

// Keyboard block moves (⌃⌘↑/↓)

test('moveTargetMovesAHeadingAsOneBlock', () => {
  const s = post(9)
  const b = row('B', s)
  assert.deepEqual(tuple(G.moveTarget(b, s, true)), [9, 5, 6, 4])
  assert.deepEqual(tuple(G.moveTarget(b, s, false)), [9, 5, 6, 7])
})

test('moveTargetAtTheLastListedBlock', () => {
  // A paragraph and a final table; the generated paragraph at 2 is not listed.
  const s = snapshot([p(0, 'A'), glyph(1, 'table', 'Table', 'a')], { count: 3 })
  const r = rows(s)
  assert.deepEqual(tuple(G.moveTarget(r[0], s, false), ['from', 'to', 'gap']), [0, 1, 2])
  assert.deepEqual(tuple(G.moveTarget(r[1], s, true), ['from', 'to', 'gap']), [1, 2, 0])
  assert.equal(G.moveTarget(r[1], s, false), null)
  assert.equal(G.moveTarget(r[0], s, true), null)
})

// Row labels

test('aHeadingRowShowsItsText', () => {
  assert.equal(G.rowLabel(row('A', post())), 'A')
})

test('otherRowsShowOnlyTheirType', () => {
  // Like Gutenberg's List View: a block's text is not shown, only read by VoiceOver.
  const r = rows(snapshot([p(0, 'Alpha body text'), glyph(1, 'table', 'Table', 'Col A')]))
  assert.equal(G.rowLabel(r[0]), 'Paragraph')
  assert.equal(G.rowLabel(r[1]), 'Table')
})

test('anEmptyBlockShowsItsLabelAlone', () => {
  const r = rows(snapshot([p(0, ''), glyph(1, 'image', 'Image'), h(2, '', 2, 3)]))
  assert.equal(G.rowLabel(r[0]), 'Paragraph')
  assert.equal(G.rowLabel(r[1]), 'Image')
  assert.equal(G.rowLabel(r[2]), 'Heading 2', 'an empty heading')
})

// Deleting

test('indexAfterRemovalShiftsLaterBlocksAndDropsDeletedOnes', () => {
  const r = { from: 2, to: 5 }
  assert.equal(G.indexAfterRemoval(1, r), 1)
  assert.equal(G.indexAfterRemoval(2, r), null)
  assert.equal(G.indexAfterRemoval(4, r), null)
  assert.equal(G.indexAfterRemoval(5, r), 2)
  assert.equal(G.indexAfterRemoval(9, r), 6)
})

test('aDeletedRowsIDDoesNotPassToASameLookingRowBelow', () => {
  // Three separators read the same (empty title); the middle one is deleted.
  const sep = i => glyph(i, 'separator', 'Separator')
  const before = rows(snapshot([p(0, 'a'), sep(1), sep(2), sep(3)]))
  const after = G.rows(snapshot([p(0, 'a'), sep(1), sep(2)], { rev: 2, removed: { from: 2, to: 3 } }), before)
  assert.deepEqual(ids(after), [before[0].id, before[1].id, before[3].id])
})

const afterSectionA = () => snapshot([
  p(0, 'Intro'), h(1, 'B', 2, 4), p(2, 'b'), glyph(3, 'accordion', 'Accordion', 'One'),
  h(4, 'C', 2, 6), p(5, 'c'),
], { rev: 2, removed: { from: 1, to: 5 } })

test('rowIDsAfterASectionDeleteFollowTheirRows', () => {
  const before = rows(post())
  // A's section (1..<5) deleted.
  const after = G.rows(afterSectionA(), before)
  for (const title of ['Intro', 'B', 'b', 'One', 'C', 'c']) assert.equal(idOf(after, title), idOf(before, title), title)
})

test('aDeletedSelectionPassesToTheRowThatTookItsPlace', () => {
  const before = rows(post())
  const after = G.rows(afterSectionA(), before)
  const removed = { from: 1, to: 5 }
  assert.equal(G.selectionAfterRemoval(idOf(before, 'A1'), before, after, removed), idOf(after, 'B'))
  const c = idOf(before, 'c')
  assert.equal(G.selectionAfterRemoval(c, before, after, removed), c, 'a right-click delete on another row keeps the selection')
  assert.equal(G.selectionAfterRemoval(null, before, after, removed), null)
})

test('deletingTheLastRowSelectsTheRowAbove', () => {
  const before = rows(snapshot([p(0, 'a'), p(1, 'b'), p(2, 'c')]))
  const removed = { from: 2, to: 3 }
  const after = G.rows(snapshot([p(0, 'a'), p(1, 'b')], { rev: 2, removed }), before)
  assert.equal(G.selectionAfterRemoval(before[2].id, before, after, removed), before[1].id)
})

test('indexAfterInsertionShiftsBlocksFromTheRangeOn', () => {
  const r = { from: 2, to: 4 }
  assert.equal(G.indexAfterInsertion(1, r), 1)
  assert.equal(G.indexAfterInsertion(2, r), 4)
  assert.equal(G.indexAfterInsertion(5, r), 7)
})

test('undoingADeleteKeepsTheSelectionOnTheSurvivingRow', () => {
  // Two captionless images; the second is selected and the first deleted from its menu.
  const img = i => glyph(i, 'image', 'Image')
  const start = rows(snapshot([img(0), img(1)]))
  const selected = start[1].id
  const afterDelete = G.rows(snapshot([img(0)], { rev: 2, removed: { from: 0, to: 1 } }), start)
  assert.deepEqual(ids(afterDelete), [selected])
  const afterUndo = G.rows(snapshot([img(0), img(1)], { rev: 3, inserted: { from: 0, to: 1 } }), afterDelete)
  assert.equal(afterUndo[1].id, selected, 'the surviving image keeps its row')
  assert.notEqual(afterUndo[0].id, selected, 'the restored image gets a new one, not the selection')
})

test('deleteTargetIsTheRowsBlockAloneEvenForAHeading', () => {
  const s = post(3)
  assert.deepEqual(tuple(G.deleteTarget(row('A', s), s), ['rev', 'from', 'to']), [3, 1, 2])
  assert.deepEqual(tuple(G.deleteTarget(row('c', s), s), ['rev', 'from', 'to']), [3, 9, 10])
})

test('sectionDeleteTargetCoversTheSectionAndItsSubsections', () => {
  const s = post(3)
  assert.deepEqual(tuple(G.sectionDeleteTarget(row('A', s), s), ['rev', 'from', 'to']), [3, 1, 5])
  assert.deepEqual(tuple(G.sectionDeleteTarget(row('A1', s), s), ['rev', 'from', 'to']), [3, 3, 5])
  assert.equal(G.sectionDeleteTarget(row('a', s), s), null, 'not a heading')
  assert.equal(G.sectionDeleteTitle(row('A', s)), 'Delete Section (4 Blocks)')
})

test('aHeadingWithNothingUnderItHasNoSectionDelete', () => {
  const s = snapshot([h(0, 'A', 2, 1), h(1, 'B', 2, 3), p(2, 'b')])
  assert.equal(G.sectionDeleteTarget(row('A', s), s), null)
  assert.equal(G.sectionDeleteTitle(row('A', s)), 'Delete Section')
  assert.notEqual(G.deleteTarget(row('A', s), s), null)
})

test('deleteTargetIsNilForARowTheSnapshotNoLongerLists', () => {
  // A row kept from an older snapshot, its block gone: the delete must not reach another block.
  const stale = row('c', post())
  const shorter = snapshot([p(0, 'Intro'), p(1, 'a')], { rev: 4 })
  assert.equal(G.deleteTarget(stale, shorter), null)
})

test('aSelectionTheListNeverHadIsDroppedAfterADelete', () => {
  const before = rows(snapshot([p(0, 'a'), p(1, 'b')]))
  const removed = { from: 0, to: 1 }
  const after = G.rows(snapshot([p(0, 'b')], { rev: 2, removed }), before)
  const unknown = max(before) + 100
  assert.equal(G.selectionAfterRemoval(unknown, before, after, removed), null)
})

test('deletingEveryBlockSelectsTheEmptyParagraphLeftInTheirPlace', () => {
  const before = rows(snapshot([p(0, 'a'), p(1, 'b')]))
  const removed = { from: 0, to: 2 }
  const after = G.rows(snapshot([p(0, '')], { rev: 2, removed }), before)
  assert.ok(!ids(before).includes(after[0].id), 'the new paragraph takes no deleted row\'s ID')
  assert.equal(G.selectionAfterRemoval(before[1].id, before, after, removed), after[0].id)
})

// Pane

test('glyphShapesMatchTheEditorGrip', () => {
  // outline-panel.js's copy of blockGlyphSVG (block-grip.js): every shape.
  const grip = fs.readFileSync(path.resolve(__dirname, '../Sources/QuillKit/Resources/block-grip.js'), 'utf8')
  const body = grip.slice(grip.indexOf('function blockGlyphSVG'))
  const fn = body.slice(0, body.indexOf('\n}\n'))
  const shapes = Object.fromEntries([...fn.matchAll(/^\s+(\w+): '(.*)',$/gm)].map(m => [m[1], m[2]]))
  assert.equal(Object.keys(shapes).length, 16)
  assert.deepEqual(glyphShapes, shapes)
})
