import AppKit
import Foundation
import Testing
@testable import QuillKit

/// The Outline pane's snapshot model, row identity, ⌘ section moves and row labels
/// (docs/superpowers/specs/2026-12-05-document-outline-design.md, revised by
/// 2026-12-05-outline-single-view-design.md).
@Suite struct OutlineModelTests {

    // MARK: - Fixtures

    private static func marker(_ value: String, _ label: String, kind: String = "text") -> OutlineMarker {
        OutlineMarker(kind: kind, value: value, label: label)
    }

    private static func p(_ index: Int, _ text: String) -> OutlineBlock {
        OutlineBlock(index: index, marker: marker("¶", "Paragraph"), text: text, level: nil, sectionEnd: nil)
    }

    private static func h(_ index: Int, _ text: String, _ level: Int, end: Int) -> OutlineBlock {
        OutlineBlock(index: index, marker: marker("h\(level)", "Heading \(level)"), text: text, level: level, sectionEnd: end)
    }

    private static func glyph(_ index: Int, _ value: String, _ label: String, _ text: String = "") -> OutlineBlock {
        OutlineBlock(index: index, marker: marker(value, label, kind: "glyph"), text: text, level: nil, sectionEnd: nil)
    }

    private static func snapshot(_ blocks: [OutlineBlock], count: Int? = nil, rev: Int = 1, moved: OutlineMove? = nil, removed: OutlineRange? = nil, inserted: OutlineRange? = nil) -> OutlineSnapshot {
        OutlineSnapshot(rev: rev, movableCount: count ?? blocks.count, blocks: blocks, moved: moved, removed: removed, inserted: inserted)
    }

    /// Intro (0), H2 A (1), a (2), H3 A1 (3), a1 (4), H2 B (5), b (6), Accordion (7), H2 C (8), c (9).
    private static func post(rev: Int = 1) -> OutlineSnapshot {
        snapshot([
            p(0, "Intro"),
            h(1, "A", 2, end: 5), p(2, "a"),
            h(3, "A1", 3, end: 5), p(4, "a1"),
            h(5, "B", 2, end: 8), p(6, "b"), glyph(7, "accordion", "Accordion", "One"),
            h(8, "C", 2, end: 10), p(9, "c"),
        ], rev: rev)
    }

    private static func rows(_ s: OutlineSnapshot) -> [OutlineRow] {
        OutlineGeometry.rows(s, previous: [])
    }

    private static func row(_ title: String, in s: OutlineSnapshot) -> OutlineRow {
        rows(s).first { $0.title == title }!
    }

    private static func offset(_ title: String, in s: OutlineSnapshot) -> Int {
        rows(s).firstIndex { $0.title == title }!
    }

    // MARK: - Decoding

    @Test func decodesABlocksMessageWithSectionEndOnHeadings() throws {
        let body: [String: Any] = [
            "rev": NSNumber(value: 7),
            "snapshot": [
                "movableCount": 3,
                "blocks": [
                    ["index": 0, "marker": ["kind": "text", "value": "h2", "label": "Heading 2"], "text": "Head", "level": 2, "sectionEnd": 2],
                    ["index": 1, "marker": ["kind": "text", "value": "¶", "label": "Paragraph"], "text": "Hi"],
                ],
            ] as [String: Any],
            "moved": ["from": 2, "to": 4, "newFrom": 0],
        ]
        let s = try #require(OutlineSnapshot.decode(body))
        #expect(s.rev == 7)
        #expect(s.movableCount == 3)
        #expect(s.blocks == [
            OutlineBlock(index: 0, marker: Self.marker("h2", "Heading 2"), text: "Head", level: 2, sectionEnd: 2),
            OutlineBlock(index: 1, marker: Self.marker("¶", "Paragraph"), text: "Hi", level: nil, sectionEnd: nil),
        ])
        #expect(s.moved == OutlineMove(from: 2, to: 4, newFrom: 0))
        #expect(s.codeView == false)
    }

    @Test func decodesCodeViewOnlyWhenTheEditorSaysSo() throws {
        let body: [String: Any] = [
            "rev": 3,
            "snapshot": ["movableCount": 0, "blocks": [] as [Any]] as [String: Any],
            "codeView": true,
        ]
        #expect(try #require(OutlineSnapshot.decode(body)).codeView == true)
    }

    @Test func malformedMessagesDecodeAsNil() {
        #expect(OutlineSnapshot.decode("nope") == nil)
        #expect(OutlineSnapshot.decode(["rev": 1]) == nil)
        #expect(OutlineSnapshot.decode(["rev": 1, "snapshot": ["movableCount": 0]]) == nil, "no blocks")
        // The old Headings shape is not a snapshot any more.
        #expect(OutlineSnapshot.decode(["rev": 1, "snapshot": ["view": "headings", "movableCount": 0, "headings": []]]) == nil)
    }

    // MARK: - Row identity

    @Test func rowIDsSurviveATextEdit() {
        let before = Self.rows(Self.post())
        var blocks = Self.post().blocks
        blocks[4] = Self.p(4, "a1 edited")
        let after = OutlineGeometry.rows(Self.snapshot(blocks, rev: 2), previous: before)
        #expect(after.map(\.id) == before.map(\.id))
        #expect(after[4].title == "a1 edited")
    }

    @Test func rowIDsAfterAMoveFollowTheirRows() {
        let before = Self.rows(Self.post())
        // A's section (1..<5) dropped at gap 8, after B and its Accordion.
        let moved = Self.snapshot([
            Self.p(0, "Intro"),
            Self.h(1, "B", 2, end: 4), Self.p(2, "b"), Self.glyph(3, "accordion", "Accordion", "One"),
            Self.h(4, "A", 2, end: 8), Self.p(5, "a"), Self.h(6, "A1", 3, end: 8), Self.p(7, "a1"),
            Self.h(8, "C", 2, end: 10), Self.p(9, "c"),
        ], rev: 2, moved: OutlineMove(from: 1, to: 5, newFrom: 4))
        let after = OutlineGeometry.rows(moved, previous: before)
        let id = { (rows: [OutlineRow], title: String) in rows.first { $0.title == title }!.id }
        for title in ["Intro", "A", "a", "A1", "a1", "B", "b", "One", "C", "c"] {
            #expect(id(after, title) == id(before, title), "\(title)")
        }
    }

    @Test func swappingSameShapedSectionsKeepsIdentity() {
        let before = OutlineGeometry.rows(Self.snapshot([
            Self.h(0, "X", 2, end: 2), Self.p(1, "x"), Self.h(2, "Y", 2, end: 4), Self.p(3, "y"),
        ]), previous: [])
        let after = OutlineGeometry.rows(Self.snapshot([
            Self.h(0, "Y", 2, end: 2), Self.p(1, "y"), Self.h(2, "X", 2, end: 4), Self.p(3, "x"),
        ], rev: 2, moved: OutlineMove(from: 0, to: 2, newFrom: 2)), previous: before)
        #expect(after.first { $0.topIndex == 2 }!.id == before.first { $0.title == "X" }!.id)
        #expect(after.first { $0.topIndex == 0 }!.id == before.first { $0.title == "Y" }!.id)
    }

    @Test func undoingASwapOfSameShapedSectionsKeepsEachRowOnItsBlock() {
        // An undo carries no `moved`, and both sections are (H2, paragraph): position alone would
        // hand X's ID to Y, and the selection would move to the other heading.
        let before = OutlineGeometry.rows(Self.snapshot([
            Self.h(0, "Y", 2, end: 2), Self.p(1, "y"), Self.h(2, "X", 2, end: 4), Self.p(3, "x"),
        ]), previous: [])
        let after = OutlineGeometry.rows(Self.snapshot([
            Self.h(0, "X", 2, end: 2), Self.p(1, "x"), Self.h(2, "Y", 2, end: 4), Self.p(3, "y"),
        ], rev: 2), previous: before)
        let id = { (rows: [OutlineRow], title: String) in rows.first { $0.title == title }!.id }
        for title in ["X", "x", "Y", "y"] {
            #expect(id(after, title) == id(before, title), "\(title)")
        }
    }

    @Test func swappingSameTitledSectionsKeepsTheMovedRowsID() {
        // Two sections that read the same: only `moved` can tell them apart.
        let same = Self.snapshot([
            Self.h(0, "Features", 2, end: 2), Self.p(1, "same"), Self.h(2, "Features", 2, end: 4), Self.p(3, "same"),
        ])
        let before = OutlineGeometry.rows(same, previous: [])
        let after = OutlineGeometry.rows(Self.snapshot(same.blocks, rev: 2, moved: OutlineMove(from: 2, to: 4, newFrom: 0)), previous: before)
        #expect(after.map(\.id) == [before[2].id, before[3].id, before[0].id, before[1].id])
    }

    @Test func indexAfterMoveMapsInsideAndOutsideTheRange() {
        let m = OutlineMove(from: 1, to: 3, newFrom: 4)
        // New order [0, 3, 4, 5, 1, 2, 6].
        #expect((0...6).map { OutlineGeometry.indexAfterMove($0, m) } == [0, 4, 5, 1, 2, 3, 6])
        let up = OutlineMove(from: 4, to: 6, newFrom: 1)
        // New order [0, 4, 5, 1, 2, 3, 6].
        #expect((0...6).map { OutlineGeometry.indexAfterMove($0, up) } == [0, 3, 4, 5, 1, 2, 6])
    }

    @Test func noMoveAndAChangedStructureMatchesByTitle() {
        let before = Self.rows(Self.post())
        // A paragraph added at the top shifts every block down by one.
        let added = Self.snapshot([Self.p(0, "New")] + Self.post().blocks.map {
            OutlineBlock(index: $0.index + 1, marker: $0.marker, text: $0.text, level: $0.level, sectionEnd: $0.sectionEnd.map { $0 + 1 })
        }, rev: 2)
        let after = OutlineGeometry.rows(added, previous: before)
        #expect(Array(after.dropFirst()).map(\.id) == before.map(\.id))
        #expect(after[0].id > before.map(\.id).max()!)
    }

    @Test func repeatedRowsEachKeepTheirOwnIDWhenMatchedByTitle() {
        // Two separators read the same (kind, level, title): each previous row is taken once, so
        // they keep two IDs in order rather than both taking the first, a duplicate List ID.
        let sep = { (index: Int) in OutlineBlock(index: index, marker: Self.marker("—", "Separator"), text: "", level: nil, sectionEnd: nil) }
        let before = Self.rows(Self.snapshot([sep(0), sep(1), Self.p(2, "x")]))
        let added = Self.snapshot([Self.p(0, "New"), sep(1), sep(2), Self.p(3, "x")], rev: 2)
        let after = OutlineGeometry.rows(added, previous: before)
        #expect(Array(after.dropFirst()).map(\.id) == before.map(\.id))
        #expect(Set(after.map(\.id)).count == after.count)
    }

    @Test func freshIDsAreAboveEveryPreviousID() {
        let before = Self.rows(Self.post())
        let grown = Self.snapshot(Self.post().blocks + [Self.h(10, "D", 2, end: 11)], rev: 2)
        let after = OutlineGeometry.rows(grown, previous: before)
        #expect(after.last!.id > before.map(\.id).max()!)
        #expect(Set(after.map(\.id)).count == after.count)
    }

    @Test func rowsCarryMarkerLevelAndSectionEnd() {
        let rows = Self.rows(Self.post())
        #expect(rows.map(\.topIndex) == Array(0...9))
        #expect(rows[1].marker == Self.marker("h2", "Heading 2"))
        #expect(rows[1].level == 2)
        #expect(rows[1].sectionEnd == 5)
        #expect(rows[2].sectionEnd == nil)
        #expect(rows[7].marker == Self.marker("accordion", "Accordion", kind: "glyph"))
    }

    // MARK: - ⌘ section tint

    @Test func aSelectedH2TintsItselfThroughTheRowBeforeTheNextH2() {
        let s = Self.post()
        let rows = Self.rows(s)
        let ids = OutlineGeometry.sectionRowIDs(for: Self.row("A", in: s), in: rows)
        #expect(ids == Set(rows[1...4].map(\.id)))
        // B's section runs through the Accordion, stopping before C.
        #expect(OutlineGeometry.sectionRowIDs(for: Self.row("B", in: s), in: rows) == Set(rows[5...7].map(\.id)))
    }

    @Test func anH3TintsOnlyItsOwnSection() {
        let s = Self.post()
        let rows = Self.rows(s)
        #expect(OutlineGeometry.sectionRowIDs(for: Self.row("A1", in: s), in: rows) == Set(rows[3...4].map(\.id)))
    }

    @Test func aParagraphRowHasNoSection() {
        let s = Self.post()
        #expect(OutlineGeometry.sectionRowIDs(for: Self.row("b", in: s), in: Self.rows(s)).isEmpty)
        #expect(OutlineGeometry.sectionRowIDs(for: Self.row("One", in: s), in: Self.rows(s)).isEmpty)
    }

    // MARK: - Drag

    @Test func aHeadingDraggedWithCommandMovesItsSection() {
        let s = Self.post(rev: 4)
        let rows = Self.rows(s)
        let b = Self.row("B", in: s)
        // Dropped above A's row (offset 1), a gap the old Headings rule allowed; and above A1
        // (offset 3), one it refused: an H2 landing before an H3.
        #expect(OutlineGeometry.dragMove(row: b, destination: 1, command: true, rows: rows, snapshot: s).map { [$0.rev, $0.from, $0.to, $0.gap] } == [4, 5, 8, 1])
        #expect(OutlineGeometry.dragMove(row: b, destination: 3, command: true, rows: rows, snapshot: s).map { [$0.rev, $0.from, $0.to, $0.gap] } == [4, 5, 8, 3])
        // Below the last row: the end of the post.
        #expect(OutlineGeometry.dragMove(row: b, destination: rows.count, command: true, rows: rows, snapshot: s).map { [$0.from, $0.to, $0.gap] } == [5, 8, 10])
    }

    @Test func aHeadingDraggedWithoutCommandMovesAlone() {
        let s = Self.post()
        let rows = Self.rows(s)
        #expect(OutlineGeometry.dragMove(row: Self.row("B", in: s), destination: 1, command: false, rows: rows, snapshot: s).map { [$0.from, $0.to, $0.gap] } == [5, 6, 1])
    }

    @Test func aParagraphDraggedWithCommandIsABlockMove() {
        let s = Self.post()
        let rows = Self.rows(s)
        #expect(OutlineGeometry.dragMove(row: Self.row("b", in: s), destination: 0, command: true, rows: rows, snapshot: s).map { [$0.from, $0.to, $0.gap] } == [6, 7, 0])
    }

    @Test func aDropBelowTheLastRowGoesPastTheUnlistedGeneratedParagraph() {
        // A paragraph and a final table: the generated paragraph at 2 is not a row, so the rows
        // end before movableCount. Below the last row is the post's end, gap 3, not gap 2.
        let s = Self.snapshot([Self.p(0, "A"), Self.glyph(1, "table", "Table", "a")], count: 3)
        let rows = Self.rows(s)
        #expect(OutlineGeometry.blockDropGap(toRowOffset: rows.count, in: rows, movableCount: s.movableCount) == 3)
        #expect(OutlineGeometry.dragMove(row: rows[0], destination: rows.count, command: false, rows: rows, snapshot: s).map { [$0.from, $0.to, $0.gap] } == [0, 1, 3])
        #expect(OutlineGeometry.dragMove(row: rows[0], destination: 1, command: false, rows: rows, snapshot: s) == nil, "just below itself")
    }

    @Test func aDropOnItsOwnRangeIsNil() {
        let s = Self.post()
        let rows = Self.rows(s)
        let b = Self.row("B", in: s)
        for destination in [5, 6, 7, 8] {
            #expect(OutlineGeometry.dragMove(row: b, destination: destination, command: true, rows: rows, snapshot: s) == nil, "section, \(destination)")
        }
        for destination in [5, 6] {
            #expect(OutlineGeometry.dragMove(row: b, destination: destination, command: false, rows: rows, snapshot: s) == nil, "heading alone, \(destination)")
        }
    }

    // MARK: - Keyboard section moves (⇧⌃⌘↑/↓)

    @Test func sectionMoveTargetGoesToTheNearestSectionBoundary() {
        let s = Self.post(rev: 3)
        let b = Self.row("B", in: s)
        #expect(OutlineGeometry.sectionMoveTarget(b, s, up: true).map { [$0.rev, $0.from, $0.to, $0.gap] } == [3, 5, 8, 1])
        // C starts at B's own end, a no-op; the next boundary is the end of the post.
        #expect(OutlineGeometry.sectionMoveTarget(b, s, up: false).map { [$0.rev, $0.from, $0.to, $0.gap] } == [3, 5, 8, 10])
    }

    @Test func sectionMoveTargetIsNilAtTheEdges() {
        let s = Self.post()
        #expect(OutlineGeometry.sectionMoveTarget(Self.row("A", in: s), s, up: true) == nil)
        #expect(OutlineGeometry.sectionMoveTarget(Self.row("C", in: s), s, up: false) == nil)
    }

    @Test func anH3SectionCrossesIntoTheNextSection() {
        let s = Self.post()
        let a1 = Self.row("A1", in: s)
        // B has no H3, so A1's next boundary down is before C.
        #expect(OutlineGeometry.sectionMoveTarget(a1, s, up: false).map { [$0.from, $0.to, $0.gap] } == [3, 5, 8])
        #expect(OutlineGeometry.sectionMoveTarget(a1, s, up: true).map { [$0.from, $0.to, $0.gap] } == [3, 5, 1])
    }

    @Test func sectionMoveTargetIsNilForANonHeading() {
        let s = Self.post()
        #expect(OutlineGeometry.sectionMoveTarget(Self.row("b", in: s), s, up: true) == nil)
        #expect(OutlineGeometry.sectionMoveTarget(Self.row("One", in: s), s, up: false) == nil)
    }

    // MARK: - Keyboard block moves (⌃⌘↑/↓)

    @Test func moveTargetMovesAHeadingAsOneBlock() {
        let s = Self.post(rev: 9)
        let b = Self.row("B", in: s)
        #expect(OutlineGeometry.moveTarget(b, s, up: true).map { [$0.rev, $0.from, $0.to, $0.gap] } == [9, 5, 6, 4])
        #expect(OutlineGeometry.moveTarget(b, s, up: false).map { [$0.rev, $0.from, $0.to, $0.gap] } == [9, 5, 6, 7])
    }

    @Test func moveTargetAtTheLastListedBlock() {
        // A paragraph and a final table; the generated paragraph at 2 is not listed.
        let s = Self.snapshot([Self.p(0, "A"), Self.glyph(1, "table", "Table", "a")], count: 3)
        let rows = Self.rows(s)
        #expect(OutlineGeometry.moveTarget(rows[0], s, up: false).map { [$0.from, $0.to, $0.gap] } == [0, 1, 2])
        #expect(OutlineGeometry.moveTarget(rows[1], s, up: true).map { [$0.from, $0.to, $0.gap] } == [1, 2, 0])
        #expect(OutlineGeometry.moveTarget(rows[1], s, up: false) == nil)
        #expect(OutlineGeometry.moveTarget(rows[0], s, up: true) == nil)
    }

    // MARK: - Row labels

    @Test func aHeadingRowShowsItsText() {
        #expect(OutlineGeometry.rowLabel(Self.row("A", in: Self.post())) == "A")
    }

    @Test func otherRowsShowOnlyTheirType() {
        // Like Gutenberg's List View: a block's text is not shown, only read by VoiceOver.
        let rows = Self.rows(Self.snapshot([Self.p(0, "Alpha body text"), Self.glyph(1, "table", "Table", "Col A")]))
        #expect(OutlineGeometry.rowLabel(rows[0]) == "Paragraph")
        #expect(OutlineGeometry.rowLabel(rows[1]) == "Table")
    }

    @Test func anEmptyBlockShowsItsLabelAlone() {
        let rows = Self.rows(Self.snapshot([Self.p(0, ""), Self.glyph(1, "image", "Image"), Self.h(2, "", 2, end: 3)]))
        #expect(OutlineGeometry.rowLabel(rows[0]) == "Paragraph")
        #expect(OutlineGeometry.rowLabel(rows[1]) == "Image")
        #expect(OutlineGeometry.rowLabel(rows[2]) == "Heading 2", "an empty heading")
    }

    @Test func voiceOverReadsAHeadingsLevelOnce() {
        // The label is the text; "Heading 2" is the value, so it isn't read twice.
        let heading = OutlinePanel.accessibilityText(Self.row("A", in: Self.post()))
        #expect(heading.label == "A")
        #expect(heading.value == "Heading 2")
        let empty = OutlinePanel.accessibilityText(Self.rows(Self.snapshot([Self.h(0, "", 2, end: 1)]))[0])
        #expect(empty.label == "Empty heading")
        #expect(empty.value == "Heading 2")
    }

    @Test func voiceOverReadsABlocksTypeAndText() {
        let rows = Self.rows(Self.snapshot([Self.p(0, "Alpha body text"), Self.glyph(1, "image", "Image")]))
        #expect(OutlinePanel.accessibilityText(rows[0]).label == "Paragraph, Alpha body text")
        #expect(OutlinePanel.accessibilityText(rows[0]).value == "")
        #expect(OutlinePanel.accessibilityText(rows[1]).label == "Image")
    }

    // MARK: - Pane

    private static func resource(_ name: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/QuillKit/Resources/\(name)"), encoding: .utf8)
    }

    private static func matches(_ pattern: String, in text: String) -> [[String]] {
        let regex = try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (1..<match.numberOfRanges).map { String(text[Range(match.range(at: $0), in: text)!]) }
        }
    }

    @Test func glyphShapesMatchTheEditorGrip() throws {
        // The Outline's copy of blockGlyphSVG (block-grip.js): every shape, and the <svg> around it.
        let grip = try Self.resource("block-grip.js")
        let body = try #require(grip.range(of: "function blockGlyphSVG").map { String(grip[$0.lowerBound...]) })
        let function = String(body[..<body.range(of: "\n}\n")!.lowerBound])
        let shapes = Dictionary(uniqueKeysWithValues: Self.matches(#"^\s+(\w+): '(.*)',$"#, in: function).map { ($0[0], $0[1]) })
        #expect(shapes.count == 16)
        #expect(shapes == OutlinePanel.glyphShapes)
        let wrapper = Self.matches(#"return '(<svg[^']*)' \+\s*'([^']*)' \+"#, in: function)
        let open = try #require(wrapper.first).joined()
        #expect(OutlinePanel.glyphSVG("quote") == open.replacingOccurrences(of: "<svg ", with: #"<svg xmlns="http://www.w3.org/2000/svg" "#)
            + shapes["quote"]! + "</svg>")
        #expect(OutlinePanel.glyphSVG("unknown") == OutlinePanel.glyphSVG("html"))
    }

    @MainActor @Test func everyGlyphMarkerHasAShapeThatDraws() throws {
        // Every glyph value blockMarker (block-move.js) emits, read from the file.
        let move = try Self.resource("block-move.js")
        let values = Set(Self.matches(#"^\s+\w+: \['(\w+)', '[^']*'\],$"#, in: move).map { $0[0] })
            .subtracting(Self.matches(#"^\s+\w+: \['([^']*)', '[^']*'\],$"#, in: String(move[move.range(of: "function _textMarkers")!.lowerBound..<move.range(of: "function _glyphMarkers")!.lowerBound])).map { $0[0] })
            .union(Self.matches(#"kind: 'glyph', value: '(\w+)'"#, in: move).map { $0[0] })
        #expect(values.count == 16)
        for value in values {
            #expect(OutlinePanel.glyphShapes[value] != nil, "\(value)")
            let image = OutlinePanel.glyphImage(value)
            let side = OutlinePanel.glyphSize(capHeight: OutlinePanel.rowCapHeight)
            #expect(image.size == NSSize(width: side, height: side), "\(value)")
            #expect(image.isTemplate, "\(value)")
        }
    }

    @Test func aGlyphIsCentredOnTheCapitalsAndOverhangsThemEvenly() {
        // At the grip's size and weight, its middle is the capitals' middle: a full-height shape
        // (the dashed box, y 1.5–12.5 of 14) reaches as far above the capitals as below the
        // baseline, and the box stays within the line so the row keeps its height.
        let font = NSFont.systemFont(ofSize: OutlinePanel.rowTextSize)
        let size = OutlinePanel.glyphSize(capHeight: font.capHeight)
        let drop = OutlinePanel.glyphDrop(capHeight: font.capHeight)
        let stroke = OutlinePanel.glyphStrokeUnits(capHeight: font.capHeight)
        let unit = size / 14
        #expect(size == 13)
        #expect(abs(unit * stroke - OutlinePanel.gripStroke) < 0.001, "the grip's line weight")
        #expect(abs((size / 2 - drop) - font.capHeight / 2) < 0.001)
        let inkBottom = -drop + unit * (1.5 - stroke / 2)
        let inkTop = -drop + unit * (12.5 + stroke / 2)
        #expect(abs((inkTop - font.capHeight) - (-inkBottom)) < 0.001, "as far above the capitals as below the baseline")
        #expect(drop < -font.descender && size - drop < font.ascender)
    }

    @Test func thePilcrowAndBracesAreRaisedOntoTheCapitalsMiddle() {
        // Their outlines dip below the baseline (¶ by about 1.5pt, {} by about 2pt at 11pt), which
        // sat them low beside the centred glyphs. Raised by under a point; nothing else moves.
        let pilcrow = OutlinePanel.textMarkerLift("¶")
        let braces = OutlinePanel.textMarkerLift("{}")
        #expect(pilcrow > 0.5 && pilcrow < 1.1, "\(pilcrow)")
        #expect(braces > 0 && braces < 1.5, "\(braces)")
        for value in ["h2", "pre", "•", "1.", "—", "”"] {
            #expect(OutlinePanel.textMarkerLift(value) == 0, "\(value)")
        }
    }

    @Test func textMarkersAreSetAsTheGripSetsThem() throws {
        // The .block-grip-mark-* sizes in editor.html; everything else is the grip's 11px.
        let html = try Self.resource("editor.html")
        let sizes = Dictionary(uniqueKeysWithValues: Self.matches(#"^\s+\.block-grip-mark-(\w+) \{ font-size: (\d+)px"#, in: html).map { ($0[0], CGFloat(Int($0[1])!)) })
        #expect(OutlinePanel.textMarkerStyle("¶").size == sizes["pilcrow"])
        #expect(OutlinePanel.textMarkerStyle("•").size == sizes["bullet"])
        #expect(OutlinePanel.textMarkerStyle("”").size == sizes["pullquote"])
        #expect(OutlinePanel.textMarkerStyle("”").drop == 3)
        for value in ["h1", "h2", "h6", "pre"] {
            #expect(OutlinePanel.textMarkerStyle(value).size == sizes["caps"], "\(value)")
            #expect(OutlinePanel.textMarkerStyle(value).smallCaps, "\(value)")
        }
        for value in ["1.", "{}", "—"] {
            #expect(OutlinePanel.textMarkerStyle(value).size == 11, "\(value)")
            #expect(!OutlinePanel.textMarkerStyle(value).smallCaps, "\(value)")
        }
    }

    @Test func lightRowsUseTheSystemsDynamicInk() {
        // In light the drag image's redraw (of an unselected row) comes out dark, as wanted;
        // dynamic colours also follow Increase Contrast. A selected row keeps the same ink: its
        // amber wash is pale (ListSelectionBackground), not the system's solid fill.
        for secondary in [false, true] {
            #expect(OutlinePanel.fixedInkOpacity(dark: false, increasedContrast: false, secondary: secondary) == nil)
            #expect(OutlinePanel.fixedInkOpacity(dark: false, increasedContrast: true, secondary: secondary) == nil)
        }
    }

    @Test func darkRowsUseFixedInkAtTheSystemsLabelLevels() {
        // The drag image redraws the dragged row as unselected and resolves AppKit's dynamic
        // colours in the light appearance (near-black on the dark list), so every dark row's ink
        // comes from SwiftUI's own colour scheme instead, selected or not.
        #expect(OutlinePanel.fixedInkOpacity(dark: true, increasedContrast: false, secondary: false) == 0.85)
        #expect(OutlinePanel.fixedInkOpacity(dark: true, increasedContrast: false, secondary: true) == 0.55)
        #expect(OutlinePanel.fixedInkOpacity(dark: true, increasedContrast: true, secondary: false) == 1)
        #expect(OutlinePanel.fixedInkOpacity(dark: true, increasedContrast: true, secondary: true) == 0.75)
    }

    @Test func aCaretMoveInTheEditorClearsAStaleSelection() {
        // A click in the editor on another block: the grey selection would sit apart from the bar.
        #expect(OutlinePanel.caretMoveClearsSelection(selectedTopIndex: 2, current: 5, listFocused: false))
        // The caret is still in the selected row's block, or a reveal just put it there.
        #expect(!OutlinePanel.caretMoveClearsSelection(selectedTopIndex: 5, current: 5, listFocused: false))
        // Focus in the list: the selection is the user's (arrow keys, a move, an undo).
        #expect(!OutlinePanel.caretMoveClearsSelection(selectedTopIndex: 2, current: 5, listFocused: true))
        // Nothing selected, or no current block.
        #expect(!OutlinePanel.caretMoveClearsSelection(selectedTopIndex: nil, current: 5, listFocused: false))
        #expect(!OutlinePanel.caretMoveClearsSelection(selectedTopIndex: 2, current: -1, listFocused: false))
    }

    @Test func theCurrentRowBarIsHiddenOnTheSelectedRow() {
        // The selection already marks that row.
        #expect(OutlinePanel.showsCurrentBar(isCurrent: true, isSelected: false))
        #expect(!OutlinePanel.showsCurrentBar(isCurrent: true, isSelected: true))
        #expect(!OutlinePanel.showsCurrentBar(isCurrent: false, isSelected: false))
    }

    // MARK: - Announcements

    @Test func announcementNamesTheRowItLandsAbove() {
        // A's section (1..<5) dropped before C at 8.
        #expect(OutlineGeometry.announcement(movedTitle: "A", kind: "section", gap: 8, in: Self.post())
                == "Moved section A above C")
    }

    @Test func announcementForTheEndNamesTheRowAboveIt() {
        #expect(OutlineGeometry.announcement(movedTitle: "A", kind: "section", gap: 10, in: Self.post())
                == "Moved section A below c")
    }

    @Test func announcementUsesTheMarkerLabelForAnEmptyBlock() {
        let s = Self.snapshot([Self.p(0, "Intro"), Self.h(1, "Alpha", 2, end: 4), Self.p(2, "Body"), Self.glyph(3, "image", "Image")])
        #expect(OutlineGeometry.announcement(movedTitle: "Body", kind: "Paragraph", gap: 1, in: s)
                == "Moved Paragraph Body above Alpha")
        #expect(OutlineGeometry.announcement(movedTitle: "", kind: "Image", gap: 0, in: s)
                == "Moved Image above Intro")
        #expect(OutlineGeometry.announcement(movedTitle: "Intro", kind: "Paragraph", gap: 4, in: s)
                == "Moved Paragraph Intro below Image")
    }

    // MARK: - Deleting

    @Test func decodesARemovedRange() throws {
        let body: [String: Any] = [
            "rev": 4,
            "snapshot": ["movableCount": 1, "blocks": [
                ["index": 0, "marker": ["kind": "text", "value": "¶", "label": "Paragraph"], "text": "a"],
            ]] as [String: Any],
            "removed": ["from": 1, "to": 3],
        ]
        let s = try #require(OutlineSnapshot.decode(body))
        #expect(s.removed == OutlineRange(from: 1, to: 3))
        #expect(s.moved == nil)
        #expect(try #require(OutlineSnapshot.decode(["rev": 1, "snapshot": ["movableCount": 0, "blocks": [] as [Any]] as [String: Any]])).removed == nil)
    }

    @Test func indexAfterRemovalShiftsLaterBlocksAndDropsDeletedOnes() {
        let r = OutlineRange(from: 2, to: 5)
        #expect(OutlineGeometry.indexAfterRemoval(1, r) == 1)
        #expect(OutlineGeometry.indexAfterRemoval(2, r) == nil)
        #expect(OutlineGeometry.indexAfterRemoval(4, r) == nil)
        #expect(OutlineGeometry.indexAfterRemoval(5, r) == 2)
        #expect(OutlineGeometry.indexAfterRemoval(9, r) == 6)
    }

    @Test func aDeletedRowsIDDoesNotPassToASameLookingRowBelow() {
        // Three separators read the same (empty title); the middle one is deleted.
        let sep = { (i: Int) in Self.glyph(i, "separator", "Separator") }
        let before = Self.rows(Self.snapshot([Self.p(0, "a"), sep(1), sep(2), sep(3)]))
        let after = OutlineGeometry.rows(Self.snapshot([Self.p(0, "a"), sep(1), sep(2)], rev: 2,
                                                       removed: OutlineRange(from: 2, to: 3)), previous: before)
        #expect(after.map(\.id) == [before[0].id, before[1].id, before[3].id])
    }

    @Test func rowIDsAfterASectionDeleteFollowTheirRows() {
        let before = Self.rows(Self.post())
        // A's section (1..<5) deleted.
        let after = OutlineGeometry.rows(Self.snapshot([
            Self.p(0, "Intro"), Self.h(1, "B", 2, end: 4), Self.p(2, "b"), Self.glyph(3, "accordion", "Accordion", "One"),
            Self.h(4, "C", 2, end: 6), Self.p(5, "c"),
        ], rev: 2, removed: OutlineRange(from: 1, to: 5)), previous: before)
        let id = { (rows: [OutlineRow], title: String) in rows.first { $0.title == title }!.id }
        for title in ["Intro", "B", "b", "One", "C", "c"] {
            #expect(id(after, title) == id(before, title), "\(title)")
        }
    }

    @Test func aDeletedSelectionPassesToTheRowThatTookItsPlace() {
        let before = Self.rows(Self.post())
        let after = OutlineGeometry.rows(Self.snapshot([
            Self.p(0, "Intro"), Self.h(1, "B", 2, end: 4), Self.p(2, "b"), Self.glyph(3, "accordion", "Accordion", "One"),
            Self.h(4, "C", 2, end: 6), Self.p(5, "c"),
        ], rev: 2, removed: OutlineRange(from: 1, to: 5)), previous: before)
        let removed = OutlineRange(from: 1, to: 5)
        let a1 = before.first { $0.title == "A1" }!.id
        #expect(OutlineGeometry.selectionAfterRemoval(a1, previous: before, rows: after, removed: removed)
                == after.first { $0.title == "B" }!.id)
        let c = before.first { $0.title == "c" }!.id
        #expect(OutlineGeometry.selectionAfterRemoval(c, previous: before, rows: after, removed: removed) == c,
                "a right-click delete on another row keeps the selection")
        #expect(OutlineGeometry.selectionAfterRemoval(nil, previous: before, rows: after, removed: removed) == nil)
    }

    @Test func deletingTheLastRowSelectsTheRowAbove() {
        let before = Self.rows(Self.snapshot([Self.p(0, "a"), Self.p(1, "b"), Self.p(2, "c")]))
        let removed = OutlineRange(from: 2, to: 3)
        let after = OutlineGeometry.rows(Self.snapshot([Self.p(0, "a"), Self.p(1, "b")], rev: 2, removed: removed), previous: before)
        #expect(OutlineGeometry.selectionAfterRemoval(before[2].id, previous: before, rows: after, removed: removed) == before[1].id)
    }

    @Test func decodesAnInsertedRange() throws {
        let body: [String: Any] = [
            "rev": 5,
            "snapshot": ["movableCount": 0, "blocks": [] as [Any]] as [String: Any],
            "inserted": ["from": 0, "to": 2],
        ]
        #expect(try #require(OutlineSnapshot.decode(body)).inserted == OutlineRange(from: 0, to: 2))
    }

    @Test func indexAfterInsertionShiftsBlocksFromTheRangeOn() {
        let r = OutlineRange(from: 2, to: 4)
        #expect(OutlineGeometry.indexAfterInsertion(1, r) == 1)
        #expect(OutlineGeometry.indexAfterInsertion(2, r) == 4)
        #expect(OutlineGeometry.indexAfterInsertion(5, r) == 7)
    }

    @Test func undoingADeleteKeepsTheSelectionOnTheSurvivingRow() {
        // Two captionless images; the second is selected and the first deleted from its menu.
        let img = { (i: Int) in Self.glyph(i, "image", "Image") }
        let start = Self.rows(Self.snapshot([img(0), img(1)]))
        let selected = start[1].id
        let afterDelete = OutlineGeometry.rows(Self.snapshot([img(0)], rev: 2, removed: OutlineRange(from: 0, to: 1)), previous: start)
        #expect(afterDelete.map(\.id) == [selected])
        let afterUndo = OutlineGeometry.rows(Self.snapshot([img(0), img(1)], rev: 3, inserted: OutlineRange(from: 0, to: 1)), previous: afterDelete)
        #expect(afterUndo[1].id == selected, "the surviving image keeps its row")
        #expect(afterUndo[0].id != selected, "the restored image gets a new one, not the selection")
    }

    @Test func deleteTargetIsTheRowsBlockAloneEvenForAHeading() {
        let s = Self.post(rev: 3)
        #expect(OutlineGeometry.deleteTarget(Self.row("A", in: s), s)! == (3, 1, 2))
        #expect(OutlineGeometry.deleteTarget(Self.row("c", in: s), s)! == (3, 9, 10))
    }

    @Test func deleteTargetIsNilForARowTheSnapshotNoLongerLists() {
        // A row kept from an older snapshot, its block gone: the delete must not reach another block.
        let stale = Self.row("c", in: Self.post())
        let shorter = Self.snapshot([Self.p(0, "Intro"), Self.p(1, "a")], rev: 4)
        #expect(OutlineGeometry.deleteTarget(stale, shorter) == nil)
    }

    @Test func aSelectionTheListNeverHadIsDroppedAfterADelete() {
        let before = Self.rows(Self.snapshot([Self.p(0, "a"), Self.p(1, "b")]))
        let removed = OutlineRange(from: 0, to: 1)
        let after = OutlineGeometry.rows(Self.snapshot([Self.p(0, "b")], rev: 2, removed: removed), previous: before)
        let unknown = (before.map(\.id).max() ?? 0) + 100
        #expect(OutlineGeometry.selectionAfterRemoval(unknown, previous: before, rows: after, removed: removed) == nil)
    }

    @Test func deletingEveryBlockSelectsTheEmptyParagraphLeftInTheirPlace() {
        let before = Self.rows(Self.snapshot([Self.p(0, "a"), Self.p(1, "b")]))
        let removed = OutlineRange(from: 0, to: 2)
        let after = OutlineGeometry.rows(Self.snapshot([Self.p(0, "")], rev: 2, removed: removed), previous: before)
        #expect(!before.map(\.id).contains(after[0].id), "the new paragraph takes no deleted row's ID")
        #expect(OutlineGeometry.selectionAfterRemoval(before[1].id, previous: before, rows: after, removed: removed) == after[0].id)
    }

    @Test func sectionDeleteTargetCoversTheSectionAndItsSubsections() {
        let s = Self.post(rev: 3)
        #expect(OutlineGeometry.sectionDeleteTarget(Self.row("A", in: s), s)! == (3, 1, 5))
        #expect(OutlineGeometry.sectionDeleteTarget(Self.row("A1", in: s), s)! == (3, 3, 5))
        #expect(OutlineGeometry.sectionDeleteTarget(Self.row("a", in: s), s) == nil, "not a heading")
        #expect(OutlineGeometry.sectionDeleteTitle(Self.row("A", in: s)) == "Delete Section (4 Blocks)")
    }

    @Test func aHeadingWithNothingUnderItHasNoSectionDelete() {
        let s = Self.snapshot([Self.h(0, "A", 2, end: 1), Self.h(1, "B", 2, end: 3), Self.p(2, "b")])
        #expect(OutlineGeometry.sectionDeleteTarget(Self.row("A", in: s), s) == nil)
        #expect(OutlineGeometry.sectionDeleteTitle(Self.row("A", in: s)) == "Delete Section")
        #expect(OutlineGeometry.deleteTarget(Self.row("A", in: s), s) != nil)
    }

    @Test func deletionAnnouncementNamesWhatWent() {
        #expect(OutlineGeometry.deletionAnnouncement(title: "Setup", kind: "section") == "Deleted section Setup")
        #expect(OutlineGeometry.deletionAnnouncement(title: "", kind: "Image") == "Deleted Image")
    }

    // MARK: - Focus requests

    @Test func aFocusRequestIsTakenWhenThereAreRows() {
        let o = OutlinePanel.focusRequestOutcome(requested: true, hasRows: true, settled: true)
        #expect(o.focus && !o.keep)
    }

    @Test func aFocusRequestWaitsWhileThePostLoads() {
        let o = OutlinePanel.focusRequestOutcome(requested: true, hasRows: false, settled: false)
        #expect(!o.focus && o.keep)
    }

    @Test func aFocusRequestIsDroppedWhenThereIsNothingToFocus() {
        // Kept, it would fire when the first block appears and take focus from the editor.
        let o = OutlinePanel.focusRequestOutcome(requested: true, hasRows: false, settled: true)
        #expect(!o.focus && !o.keep)
    }

    @Test func noRequestDoesNothing() {
        let o = OutlinePanel.focusRequestOutcome(requested: false, hasRows: true, settled: true)
        #expect(!o.focus && !o.keep)
    }
}
