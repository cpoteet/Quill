// The Outline pane's snapshot: docs/superpowers/specs/2026-12-05-document-outline-design.md,
// revised by 2026-12-05-outline-single-view-design.md (one Blocks list; ⌘ moves a heading's section).
// Pure functions over a ProseMirror doc; editor.html posts them to Swift.
// Top-level `function` declarations only: a top-level const is not reachable as window.x.

// The section a top-level block starts, stopping before the generated trailing paragraph
// as the grip's ⌘-drag does (sectionEndFor in block-grip.js), so both move the same range.
function outlineSectionEnd(doc, index, trailingAfter) {
  const end = sectionEnd(doc, index)
  return end - 1 > index && end - 1 === generatedTrailingIndex(doc, trailingAfter) ? end - 1 : end
}

function _outlineCollapse(text) {
  return text.replace(/\s+/g, ' ').trim()
}

// A textblock's first line: its inline text up to the first hard break.
function _outlineInlineText(textblock) {
  let text = ''
  for (let i = 0; i < textblock.childCount; i++) {
    const child = textblock.child(i)
    if (child.type.name === 'hardBreak') break
    if (child.isText) text += child.text
  }
  return _outlineCollapse(text)
}

function outlineFirstLine(node) {
  let textblock = node.isTextblock ? node : null
  if (!textblock) {
    node.descendants(child => {
      if (textblock) return false
      if (child.isTextblock) { textblock = child; return false }
      return true
    })
  }
  if (!textblock) return ''
  const text = _outlineInlineText(textblock)
  if (text.length <= 120) return text
  // Never between a surrogate pair's halves: WebKit hands Swift the lone half, which is not
  // valid UTF-8, and OutlineSnapshot.decode then drops the whole snapshot.
  const high = text.charCodeAt(118)
  const cut = high >= 0xD800 && high <= 0xDBFF ? 118 : 119
  return text.slice(0, cut) + '…'
}

function blocksSnapshot(doc, trailingAfter) {
  const count = movableCount(doc)
  const generated = generatedTrailingIndex(doc, trailingAfter)
  const blocks = []
  for (let index = 0; index < count; index++) {
    if (index === generated) continue
    const node = doc.child(index)
    const entry = { index, marker: blockMarker(node), text: outlineFirstLine(node) }
    if (node.type.name === 'heading') {
      entry.level = node.attrs.level
      // So Swift can tint a section and send its move without its own copy of the rule.
      entry.sectionEnd = outlineSectionEnd(doc, index, trailingAfter)
    }
    blocks.push(entry)
  }
  return { movableCount: count, blocks }
}
