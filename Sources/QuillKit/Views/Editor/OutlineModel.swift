import Foundation

// The Outline pane's model: the snapshot the editor posts (`outline.js`), stable row IDs, the
// rows a ⌘ section move covers, and every drop and keyboard target, computed here once so the
// drag, the keyboard and the right-click menu share one rule.
// Spec: docs/superpowers/specs/2026-12-05-document-outline-design.md, revised by
// docs/superpowers/specs/2026-12-05-outline-single-view-design.md (one Blocks list).

public struct OutlineMarker: Decodable, Equatable, Sendable {
    public let kind: String
    public let value: String
    public let label: String

    public init(kind: String, value: String, label: String) {
        self.kind = kind
        self.value = value
        self.label = label
    }
}

/// One movable top-level block. Headings carry `level` and `sectionEnd`, the end of the section
/// they start (`outlineSectionEnd`, as the grip's ⌘-drag computes it).
public struct OutlineBlock: Decodable, Equatable, Sendable {
    public let index: Int
    public let marker: OutlineMarker
    public let text: String
    public let level: Int?
    public let sectionEnd: Int?

    public init(index: Int, marker: OutlineMarker, text: String, level: Int?, sectionEnd: Int?) {
        self.index = index
        self.marker = marker
        self.text = text
        self.level = level
        self.sectionEnd = sectionEnd
    }
}

/// A successful outline move: top-level blocks `from..<to` now start at `newFrom`.
public struct OutlineMove: Decodable, Equatable, Sendable {
    public let from: Int
    public let to: Int
    public let newFrom: Int

    public init(from: Int, to: Int, newFrom: Int) {
        self.from = from
        self.to = to
        self.newFrom = newFrom
    }
}

/// Top-level blocks `from..<to` deleted from the pane (`removed`: every block after them is
/// `to - from` places earlier), or brought back by undoing that delete (`inserted`: every block
/// from `from` on is `to - from` places later).
public struct OutlineRange: Decodable, Equatable, Sendable {
    public let from: Int
    public let to: Int

    public init(from: Int, to: Int) {
        self.from = from
        self.to = to
    }
}

public struct OutlineSnapshot: Equatable, Sendable {
    public let rev: Int
    public let movableCount: Int
    public let blocks: [OutlineBlock]
    public let moved: OutlineMove?
    public let removed: OutlineRange?
    public let inserted: OutlineRange?
    /// Code view is open: the visual editor is hidden, so the pane can neither reveal nor move a
    /// block, and says so instead of listing rows that would do nothing.
    public let codeView: Bool

    public init(rev: Int, movableCount: Int, blocks: [OutlineBlock], moved: OutlineMove?, removed: OutlineRange? = nil, inserted: OutlineRange? = nil, codeView: Bool = false) {
        self.rev = rev
        self.movableCount = movableCount
        self.blocks = blocks
        self.moved = moved
        self.removed = removed
        self.inserted = inserted
        self.codeView = codeView
    }

    private struct Wire: Decodable {
        struct Body: Decodable {
            let movableCount: Int
            let blocks: [OutlineBlock]
        }
        let rev: Int
        let snapshot: Body
        let moved: OutlineMove?
        let removed: OutlineRange?
        let inserted: OutlineRange?
        let codeView: Bool?
    }

    /// Decodes an `outlineChanged` message body; nil for anything malformed.
    public static func decode(_ body: Any) -> OutlineSnapshot? {
        guard JSONSerialization.isValidJSONObject(body),
              let data = try? JSONSerialization.data(withJSONObject: body),
              let wire = try? JSONDecoder().decode(Wire.self, from: data) else { return nil }
        return OutlineSnapshot(rev: wire.rev, movableCount: wire.snapshot.movableCount,
                               blocks: wire.snapshot.blocks, moved: wire.moved, removed: wire.removed, inserted: wire.inserted,
                               codeView: wire.codeView ?? false)
    }
}

public struct OutlineRow: Identifiable, Equatable, Sendable {
    public let id: Int
    public let topIndex: Int
    public let level: Int?
    public let title: String
    public let marker: OutlineMarker
    /// Headings only: the end of the section the heading starts.
    public let sectionEnd: Int?

    public init(id: Int, topIndex: Int, level: Int?, title: String, marker: OutlineMarker, sectionEnd: Int?) {
        self.id = id
        self.topIndex = topIndex
        self.level = level
        self.title = title
        self.marker = marker
        self.sectionEnd = sectionEnd
    }

    var kind: String { marker.value }

    func withID(_ id: Int) -> OutlineRow {
        OutlineRow(id: id, topIndex: topIndex, level: level, title: title, marker: marker, sectionEnd: sectionEnd)
    }
}

public enum OutlineGeometry {

    // MARK: Rows

    /// The snapshot's rows, reusing IDs from `previous` so typing never rebuilds the list and a
    /// moved block or section keeps its selection. The first rule that fits:
    /// 1. a move, a delete from the pane, or an undo or redo of either (the editor sends each
    ///    one's mapping): each previous row's ID follows its block (`indexFollowed`). A deleted
    ///    row's ID goes with it, and a row an undo brings back gets a new one: by title either
    ///    would pass to the next separator, image or empty paragraph, which all read as "";
    /// 2. the same (topIndex, kind, level) sequence with at most one title changed (typing): IDs by
    ///    position. More than one changed title is blocks trading places with no `moved` (an undo of
    ///    a move), which position would hand to the wrong block;
    /// 3. otherwise: each new row takes the first unused previous row with its (kind, level, title).
    public static func rows(_ s: OutlineSnapshot, previous: [OutlineRow]) -> [OutlineRow] {
        let fresh = s.blocks.map {
            OutlineRow(id: -1, topIndex: $0.index, level: $0.level, title: $0.text, marker: $0.marker,
                       sectionEnd: $0.level == nil ? nil : $0.sectionEnd)
        }
        var nextID = (previous.map(\.id).max() ?? -1) + 1
        var ids = [Int?](repeating: nil, count: fresh.count)

        if s.moved != nil || s.removed != nil || s.inserted != nil {
            var slot: [Int: Int] = [:]
            for (i, row) in fresh.enumerated() { slot[row.topIndex] = i }
            for old in previous {
                guard let index = indexFollowed(old.topIndex, s), let i = slot[index], ids[i] == nil,
                      fresh[i].kind == old.kind, fresh[i].level == old.level else { continue }
                ids[i] = old.id
            }
        } else if fresh.count == previous.count,
                  zip(fresh, previous).allSatisfy({ $0.topIndex == $1.topIndex && $0.kind == $1.kind && $0.level == $1.level }),
                  zip(fresh, previous).filter({ $0.title != $1.title }).count <= 1 {
            ids = previous.map(\.id)
        } else {
            var used = Set<Int>()
            for (i, row) in fresh.enumerated() {
                guard let j = previous.indices.first(where: {
                    !used.contains($0) && previous[$0].kind == row.kind && previous[$0].level == row.level && previous[$0].title == row.title
                }) else { continue }
                used.insert(j)
                ids[i] = previous[j].id
            }
        }

        return fresh.enumerated().map { i, row in
            if let id = ids[i] { return row.withID(id) }
            defer { nextID += 1 }
            return row.withID(nextID)
        }
    }

    /// Where top-level index `i` sits after `m`.
    public static func indexAfterMove(_ i: Int, _ m: OutlineMove) -> Int {
        let n = m.to - m.from
        if i >= m.from && i < m.to { return m.newFrom + (i - m.from) }
        let j = i >= m.to ? i - n : i
        return j >= m.newFrom ? j + n : j
    }

    /// Where top-level index `i` sits after the snapshot's own edit; nil for a deleted block.
    static func indexFollowed(_ i: Int, _ s: OutlineSnapshot) -> Int? {
        if let m = s.moved { return indexAfterMove(i, m) }
        if let r = s.removed { return indexAfterRemoval(i, r) }
        if let r = s.inserted { return indexAfterInsertion(i, r) }
        return i
    }

    /// Where top-level index `i` sits once blocks `r` are back.
    public static func indexAfterInsertion(_ i: Int, _ r: OutlineRange) -> Int {
        i < r.from ? i : i + (r.to - r.from)
    }

    /// Where top-level index `i` sits after `r`; nil for a deleted block.
    public static func indexAfterRemoval(_ i: Int, _ r: OutlineRange) -> Int? {
        if i < r.from { return i }
        return i < r.to ? nil : i - (r.to - r.from)
    }

    /// The selection after a delete from the pane. A selected row that was deleted passes to the
    /// row that took its place, or the last row above when it was the last; the editor's caret
    /// goes to the same block (`deleteFromOutline`). Any other selection stays: a right-click
    /// delete on another row leaves it where it was.
    public static func selectionAfterRemoval(_ selected: OutlineRow.ID?, previous: [OutlineRow], rows: [OutlineRow], removed: OutlineRange) -> OutlineRow.ID? {
        guard let selected else { return nil }
        if rows.contains(where: { $0.id == selected }) { return selected }
        guard let old = previous.first(where: { $0.id == selected }), indexAfterRemoval(old.topIndex, removed) == nil else { return nil }
        return (rows.first { $0.topIndex == removed.from } ?? rows.last { $0.topIndex < removed.from })?.id
    }

    /// What a row reads: a heading's text, the list's landmarks; any other block, and an empty
    /// heading, its type, as Gutenberg's List View names blocks. VoiceOver still reads a block's
    /// text (`OutlinePanel.accessibilityText`).
    public static func rowLabel(_ row: OutlineRow) -> String {
        row.level != nil && !row.title.isEmpty ? row.title : row.marker.label
    }

    // MARK: Sections

    /// The top-level range a heading row's section covers; nil for any other row.
    public static func sectionRange(of row: OutlineRow) -> Range<Int>? {
        guard row.level != nil, let end = row.sectionEnd, end > row.topIndex else { return nil }
        return row.topIndex..<end
    }

    /// The rows ⌘ tints on a selected heading row: the rows its section move would carry.
    public static func sectionRowIDs(for row: OutlineRow, in rows: [OutlineRow]) -> Set<Int> {
        guard let range = sectionRange(of: row) else { return [] }
        return Set(rows.filter { range.contains($0.topIndex) }.map(\.id))
    }

    /// A drop inside or onto a range's own positions moves nothing.
    static func isNoOp(gap: Int, for range: Range<Int>) -> Bool {
        gap >= range.lowerBound && gap <= range.upperBound
    }

    /// A row dropped at SwiftUI `onMove`'s destination offset: with ⌘ held at the drop a heading
    /// row carries its section, as the editor grip's ⌘-drag does; otherwise the row's block moves
    /// alone. Either may land at any gap. Nil for a drop on its own range.
    public static func dragMove(row: OutlineRow, destination: Int, command: Bool, rows: [OutlineRow], snapshot s: OutlineSnapshot) -> (rev: Int, from: Int, to: Int, gap: Int)? {
        let range = (command ? sectionRange(of: row) : nil) ?? row.topIndex..<(row.topIndex + 1)
        let gap = blockDropGap(toRowOffset: destination, in: rows, movableCount: s.movableCount)
        guard !isNoOp(gap: gap, for: range) else { return nil }
        return (s.rev, range.lowerBound, range.upperBound, gap)
    }

    /// The gap for SwiftUI `onMove`'s destination offset.
    public static func blockDropGap(toRowOffset offset: Int, in rows: [OutlineRow], movableCount: Int) -> Int {
        offset >= rows.count ? movableCount : rows[offset].topIndex
    }

    /// ⇧⌃⌘↑/↓: a heading's section moves to the nearest section boundary that changes the order,
    /// above (up) or below (down). The boundaries are before each top-level heading of the same
    /// or a higher level, and the end of the post (the last section's end, which stops before
    /// the generated paragraph and the footnotes list). Nil at the edges and for a non-heading.
    /// `rev` is the snapshot's, as for every move.
    public static func sectionMoveTarget(_ row: OutlineRow, _ s: OutlineSnapshot, up: Bool) -> (rev: Int, from: Int, to: Int, gap: Int)? {
        guard let range = sectionRange(of: row), let level = row.level else { return nil }
        let headings = s.blocks.filter { $0.level != nil }
        var boundaries = headings.filter { ($0.level ?? .max) <= level }.map(\.index)
        if let end = headings.last?.sectionEnd { boundaries.append(end) }
        let gaps = Array(Set(boundaries)).sorted().filter { !isNoOp(gap: $0, for: range) }
        guard let gap = up ? gaps.last(where: { $0 < range.lowerBound }) : gaps.first(where: { $0 > range.upperBound }) else { return nil }
        return (s.rev, range.lowerBound, range.upperBound, gap)
    }

    /// A block moves past its neighbour (`adjacentGap` in block-move.js). The last listed block
    /// has nowhere down to go: the generated paragraph after a final table is not listed.
    public static func adjacentBlockGap(_ index: Int, _ s: OutlineSnapshot, up: Bool) -> Int? {
        guard let position = s.blocks.firstIndex(where: { $0.index == index }) else { return nil }
        if up { return index == 0 ? nil : index - 1 }
        return position == s.blocks.count - 1 ? nil : index + 2
    }

    /// ⌃⌘↑/↓ and the menu's Move Block: the row's block, heading or not, past its neighbour.
    /// Nil when it can't move that way. `rev` is the snapshot's: the editor refuses it once a
    /// newer list exists, so these indexes can never be applied to a post they were not
    /// computed from.
    public static func moveTarget(_ row: OutlineRow, _ s: OutlineSnapshot, up: Bool) -> (rev: Int, from: Int, to: Int, gap: Int)? {
        guard let gap = adjacentBlockGap(row.topIndex, s, up: up) else { return nil }
        return (s.rev, row.topIndex, row.topIndex + 1, gap)
    }

    // MARK: Deleting

    /// Delete Block (and ⌫): the row's block alone, a heading's line without its section.
    /// `rev` is the snapshot's, as for a move.
    public static func deleteTarget(_ row: OutlineRow, _ s: OutlineSnapshot) -> (rev: Int, from: Int, to: Int)? {
        guard s.blocks.contains(where: { $0.index == row.topIndex }) else { return nil }
        return (s.rev, row.topIndex, row.topIndex + 1)
    }

    /// Delete Section: a heading and everything up to the next heading of its level or higher.
    /// Nil for a non-heading, and for a heading with nothing under it, where it would delete
    /// what Delete Block does.
    public static func sectionDeleteTarget(_ row: OutlineRow, _ s: OutlineSnapshot) -> (rev: Int, from: Int, to: Int)? {
        guard let range = sectionRange(of: row), range.count > 1 else { return nil }
        return (s.rev, range.lowerBound, range.upperBound)
    }

    /// The menu item for a section delete, with the number of blocks it takes.
    public static func sectionDeleteTitle(_ row: OutlineRow) -> String {
        guard let range = sectionRange(of: row), range.count > 1 else { return "Delete Section" }
        return "Delete Section (\(range.count) Blocks)"
    }

    // MARK: Announcements

    /// The VoiceOver announcement after a delete: "Deleted section Setup", "Deleted Paragraph Hi".
    public static func deletionAnnouncement(title: String, kind: String) -> String {
        "Deleted " + [kind, title].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The VoiceOver announcement after a move: "Moved section Duet above Humidor", or "below"
    /// the last row when the move lands at the end. `kind` is "section" for a section move and
    /// the block's marker label otherwise. `s` is the snapshot the move was made from.
    public static func announcement(movedTitle: String, kind: String, gap: Int, in s: OutlineSnapshot) -> String {
        let targets = s.blocks.map { (index: $0.index, name: $0.text.isEmpty ? $0.marker.label : $0.text) }
        let subject = [kind, movedTitle].filter { !$0.isEmpty }.joined(separator: " ")
        if let above = targets.first(where: { $0.index == gap }) {
            return "Moved \(subject) above \(above.name)"
        }
        if let below = targets.last(where: { $0.index < gap }) {
            return "Moved \(subject) below \(below.name)"
        }
        return "Moved \(subject)"
    }
}
