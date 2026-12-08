// The live demo's Outline pane model: a function-for-function port of OutlineGeometry
// (Sources/QuillKit/Views/Editor/OutlineModel.swift), with the same names and argument order, so the
// demo's drag, keys and menu follow the app's one rule. A snapshot is the editor's outlineChanged message
// ({ rev, snapshot: { movableCount, blocks }, moved, removed, inserted, codeView }); Swift's tuples are
// plain objects ({ rev, from, to, gap }), a Range<Int> is { from, to }, and nil is null.
// Scripts/test-live-demo-outline.js ports OutlineModelTests.swift.
//
// A classic script: outline-panel.js reads `OutlineModel` by bare identifier; Node requires it.

const OutlineModel = (() => {
  const blocksOf = s => s.snapshot.blocks
  const movableCountOf = s => s.snapshot.movableCount
  const kind = row => row.marker.value
  const orNull = v => (v === undefined ? null : v)

  function makeRow(id, block) {
    const level = orNull(block.level)
    return { id, topIndex: block.index, level, title: block.text, marker: block.marker, sectionEnd: level === null ? null : orNull(block.sectionEnd) }
  }

  // The snapshot's rows, reusing IDs from `previous` so typing never rebuilds the list and a moved block or
  // section keeps its selection (OutlineGeometry.rows: by the edit's mapping, by position, or by title).
  function rows(s, previous) {
    const fresh = blocksOf(s).map(b => makeRow(-1, b))
    let nextID = (previous.length ? Math.max(...previous.map(r => r.id)) : -1) + 1
    let ids = fresh.map(() => null)

    if (s.moved || s.removed || s.inserted) {
      const slot = new Map(fresh.map((row, i) => [row.topIndex, i]))
      for (const old of previous) {
        const index = indexFollowed(old.topIndex, s)
        if (index === null || !slot.has(index)) continue
        const i = slot.get(index)
        if (ids[i] !== null || kind(fresh[i]) !== kind(old) || fresh[i].level !== old.level) continue
        ids[i] = old.id
      }
    } else if (fresh.length === previous.length
      && fresh.every((row, i) => row.topIndex === previous[i].topIndex && kind(row) === kind(previous[i]) && row.level === previous[i].level)
      && fresh.filter((row, i) => row.title !== previous[i].title).length <= 1) {
      ids = previous.map(r => r.id)
    } else {
      const used = new Set()
      fresh.forEach((row, i) => {
        const j = previous.findIndex((old, k) => !used.has(k) && kind(old) === kind(row) && old.level === row.level && old.title === row.title)
        if (j < 0) return
        used.add(j)
        ids[i] = previous[j].id
      })
    }

    return fresh.map((row, i) => ({ ...row, id: ids[i] !== null ? ids[i] : nextID++ }))
  }

  // Where top-level index `i` sits after move `m`.
  function indexAfterMove(i, m) {
    const n = m.to - m.from
    if (i >= m.from && i < m.to) return m.newFrom + (i - m.from)
    const j = i >= m.to ? i - n : i
    return j >= m.newFrom ? j + n : j
  }

  // Where top-level index `i` sits after the snapshot's own edit; null for a deleted block.
  function indexFollowed(i, s) {
    if (s.moved) return indexAfterMove(i, s.moved)
    if (s.removed) return indexAfterRemoval(i, s.removed)
    if (s.inserted) return indexAfterInsertion(i, s.inserted)
    return i
  }

  function indexAfterInsertion(i, r) {
    return i < r.from ? i : i + (r.to - r.from)
  }

  function indexAfterRemoval(i, r) {
    if (i < r.from) return i
    return i < r.to ? null : i - (r.to - r.from)
  }

  // The selection after a delete from the pane: a deleted selected row passes to the row that took its
  // place, or the last row above; any other selection stays.
  function selectionAfterRemoval(selected, previous, rows, removed) {
    if (selected === null || selected === undefined) return null
    if (rows.some(r => r.id === selected)) return selected
    const old = previous.find(r => r.id === selected)
    if (!old || indexAfterRemoval(old.topIndex, removed) !== null) return null
    const next = rows.find(r => r.topIndex === removed.from) || [...rows].reverse().find(r => r.topIndex < removed.from)
    return next ? next.id : null
  }

  // A heading's text; any other block, and an empty heading, its type (Gutenberg's List View).
  function rowLabel(row) {
    return row.level !== null && row.title !== '' ? row.title : row.marker.label
  }

  // Sections

  function sectionRange(row) {
    if (row.level === null || row.sectionEnd === null || !(row.sectionEnd > row.topIndex)) return null
    return { from: row.topIndex, to: row.sectionEnd }
  }

  function sectionRowIDs(row, rows) {
    const range = sectionRange(row)
    if (!range) return new Set()
    return new Set(rows.filter(r => r.topIndex >= range.from && r.topIndex < range.to).map(r => r.id))
  }

  // A drop inside or onto a range's own positions moves nothing.
  function isNoOp(gap, range) {
    return gap >= range.from && gap <= range.to
  }

  // A row dropped at a list offset: with ⌘ a heading carries its section; otherwise the block moves alone.
  function dragMove(row, destination, command, rows, s) {
    const range = (command ? sectionRange(row) : null) || { from: row.topIndex, to: row.topIndex + 1 }
    const gap = blockDropGap(destination, rows, movableCountOf(s))
    if (isNoOp(gap, range)) return null
    return { rev: s.rev, from: range.from, to: range.to, gap }
  }

  function blockDropGap(offset, rows, movableCount) {
    return offset >= rows.length ? movableCount : rows[offset].topIndex
  }

  // ⇧⌃⌘↑/↓: a heading's section to the nearest section boundary that changes the order.
  function sectionMoveTarget(row, s, up) {
    const range = sectionRange(row)
    if (!range || row.level === null) return null
    const headings = blocksOf(s).filter(b => orNull(b.level) !== null)
    const boundaries = headings.filter(b => b.level <= row.level).map(b => b.index)
    const last = headings[headings.length - 1]
    if (last && orNull(last.sectionEnd) !== null) boundaries.push(last.sectionEnd)
    const gaps = [...new Set(boundaries)].sort((a, b) => a - b).filter(g => !isNoOp(g, range))
    const gap = up ? [...gaps].reverse().find(g => g < range.from) : gaps.find(g => g > range.to)
    if (gap === undefined) return null
    return { rev: s.rev, from: range.from, to: range.to, gap }
  }

  // A block moves past its neighbour; the last listed block has nowhere down to go.
  function adjacentBlockGap(index, s, up) {
    const blocks = blocksOf(s)
    const position = blocks.findIndex(b => b.index === index)
    if (position < 0) return null
    if (up) return index === 0 ? null : index - 1
    return position === blocks.length - 1 ? null : index + 2
  }

  function moveTarget(row, s, up) {
    const gap = adjacentBlockGap(row.topIndex, s, up)
    if (gap === null) return null
    return { rev: s.rev, from: row.topIndex, to: row.topIndex + 1, gap }
  }

  // Deleting

  function deleteTarget(row, s) {
    if (!blocksOf(s).some(b => b.index === row.topIndex)) return null
    return { rev: s.rev, from: row.topIndex, to: row.topIndex + 1 }
  }

  function sectionDeleteTarget(row, s) {
    const range = sectionRange(row)
    if (!range || range.to - range.from <= 1) return null
    return { rev: s.rev, from: range.from, to: range.to }
  }

  function sectionDeleteTitle(row) {
    const range = sectionRange(row)
    if (!range || range.to - range.from <= 1) return 'Delete Section'
    return `Delete Section (${range.to - range.from} Blocks)`
  }

  return {
    rows, indexAfterMove, indexAfterInsertion, indexAfterRemoval, selectionAfterRemoval, rowLabel,
    sectionRange, sectionRowIDs, isNoOp, dragMove, blockDropGap, sectionMoveTarget, adjacentBlockGap,
    moveTarget, deleteTarget, sectionDeleteTarget, sectionDeleteTitle,
  }
})()

if (typeof module !== 'undefined') module.exports = OutlineModel
