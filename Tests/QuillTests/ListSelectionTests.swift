import AppKit
import SwiftUI
import Testing
@testable import QuillKit

/// The amber washes and lines that Quill's own list selection (`ListSelectionBackground`) and the
/// editor page share, and `NearestTableAnchor`, which hands keyboard focus to the sidebar's list.
@Suite struct ListSelectionTests {

    private static func editorHTML() throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/QuillKit/Resources/editor.html"), encoding: .utf8)
    }

    /// `color` resolved in the light or dark appearance, in sRGB.
    @MainActor private static func resolved(_ color: Color, dark: Bool) throws -> NSColor {
        let dynamic = NSColor(color)
        var out: NSColor?
        try #require(NSAppearance(named: dark ? .darkAqua : .aqua)).performAsCurrentDrawingAppearance {
            out = dynamic.usingColorSpace(.sRGB)
        }
        return try #require(out)
    }

    // MARK: - Amber washes

    @Test func amberWashOpacitiesMatchTheEditorsCSS() throws {
        // editor.html's three --amber-wash-* in :root, then the same three in body.dark. The two
        // files must move together; a change to one alone would show two ambers side by side.
        let html = try Self.editorHTML()
        let regex = try NSRegularExpression(pattern: #"--amber-wash-(faint|selection|strong):\s*color-mix\(in srgb, var\(--accent-fill\) (\d+)%, transparent\)"#)
        let found = regex.matches(in: html, range: NSRange(html.startIndex..., in: html)).map { match in
            (String(html[Range(match.range(at: 1), in: html)!]), Double(html[Range(match.range(at: 2), in: html)!])! / 100)
        }
        #expect(found.map(\.0) == ["faint", "selection", "strong", "faint", "selection", "strong"])
        guard found.count == 6 else { return }
        let levels: [Color.AmberWash] = [.faint, .selection, .strong]
        for (i, level) in levels.enumerated() {
            #expect(level.opacity.light == found[i].1, "\(level) light")
            #expect(level.opacity.dark == found[i + 3].1, "\(level) dark")
        }
    }

    @Test func amberWashStrengthsAreOrderedInBothAppearances() {
        let levels: [Color.AmberWash] = [.faint, .selection, .strong]
        #expect(levels.map(\.opacity.light) == levels.map(\.opacity.light).sorted())
        #expect(levels.map(\.opacity.dark) == levels.map(\.opacity.dark).sorted())
        for level in levels { #expect(level.opacity.dark > level.opacity.light, "\(level)") }
    }

    @MainActor @Test func amberWashResolvesToEachAppearancesOpacity() throws {
        for level in [Color.AmberWash.faint, .selection, .strong] {
            let light = try Self.resolved(.amberWash(level), dark: false)
            let dark = try Self.resolved(.amberWash(level), dark: true)
            #expect(abs(light.alphaComponent - level.opacity.light) < 0.001, "\(level) light")
            #expect(abs(dark.alphaComponent - level.opacity.dark) < 0.001, "\(level) dark")
        }
    }

    @MainActor @Test func accentLineInDarkIsTheEditorsDarkAccent() throws {
        // The editor draws its dark outlines in --accent; the native strokes must be the same amber.
        let html = try Self.editorHTML()
        let regex = try NSRegularExpression(pattern: #"body\.dark \{[^}]*--accent: #([0-9a-fA-F]{6})"#)
        let match = try #require(regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)))
        let hex = try #require(Int(html[Range(match.range(at: 1), in: html)!], radix: 16))
        let color = try Self.resolved(.accentLine, dark: true)
        #expect(Int((color.redComponent * 255).rounded()) == hex >> 16)
        #expect(Int((color.greenComponent * 255).rounded()) == (hex >> 8) & 0xFF)
        #expect(Int((color.blueComponent * 255).rounded()) == hex & 0xFF)
        #expect(color.alphaComponent == 1)
    }

    // MARK: - NearestTableAnchor

    @MainActor @Test func nearestTableIsTheSidebarsOwnNotAnEarlierTableInTheWindow() {
        // root ─ detail ─ outlineTable          (first in the window: the Outline's list)
        //      └ sidebar ─ listHost ─ sidebarTable
        //                └ anchorHost ─ anchor
        let root = NSView()
        let detail = NSView()
        let outlineTable = NSTableView()
        detail.addSubview(outlineTable)
        let sidebar = NSView()
        let listHost = NSView()
        let sidebarTable = NSTableView()
        listHost.addSubview(sidebarTable)
        let anchorHost = NSView()
        let anchorView = NSView()
        anchorHost.addSubview(anchorView)
        sidebar.addSubview(listHost)
        sidebar.addSubview(anchorHost)
        root.addSubview(detail)
        root.addSubview(sidebar)

        let anchor = NearestTableAnchor()
        anchor.view = anchorView
        #expect(anchor.nearestTable() === sidebarTable)
        #expect(anchor.nearestTable() !== outlineTable)
    }

    @MainActor @Test func nearestTableIsNilWithoutAViewOrATable() {
        let anchor = NearestTableAnchor()
        #expect(anchor.nearestTable() == nil)
        let root = NSView()
        let anchorView = NSView()
        root.addSubview(anchorView)
        root.addSubview(NSView())
        anchor.view = anchorView
        #expect(anchor.nearestTable() == nil)
    }

    @MainActor @Test func theNearestTableWinsOverAFartherOne() {
        // A table beside the anchor is found before one higher up the tree.
        let root = NSView()
        let farTable = NSTableView()
        root.addSubview(farTable)
        let host = NSView()
        let nearTable = NSTableView()
        let anchorView = NSView()
        host.addSubview(nearTable)
        host.addSubview(anchorView)
        root.addSubview(host)
        let anchor = NearestTableAnchor()
        anchor.view = anchorView
        #expect(anchor.nearestTable() === nearTable)
    }
}
