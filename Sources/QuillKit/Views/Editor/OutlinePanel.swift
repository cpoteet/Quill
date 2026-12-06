import SwiftUI

/// The Outline pane in the inspector: one row per movable top-level block.
/// Spec: docs/superpowers/specs/2026-12-05-document-outline-design.md, revised by
/// 2026-12-05-outline-single-view-design.md. The rows and their IDs come from
/// `OutlineGeometry.rows`, held by `PostEditorView` so they survive typing.
struct OutlinePanel: View {
    let snapshot: OutlineSnapshot?
    let rows: [OutlineRow]
    /// The top-level index of the caret's block (the current row), -1 for none.
    let current: Int
    /// While a post loads the pane lists nothing and accepts nothing.
    let isLoading: Bool
    @Binding var selection: OutlineRow.ID?
    /// Reveal a row in the editor; `focusEditor` hands keyboard focus to the editor too.
    let onReveal: (OutlineRow, _ focusEditor: Bool) -> Void
    /// The inspector is showing this pane. A closed inspector keeps it mounted (it slides away
    /// as itself), so the ⌘ monitor follows this rather than the view's own appearance.
    let isOpen: Bool
    /// Esc in the list hands focus back to the editor.
    let onEscape: () -> Void
    /// Move top-level blocks `from..<to` to `gap`; the editor checks it against the post first.
    /// `rev` is the snapshot the indexes came from; the editor refuses it once a newer one exists.
    let onMove: (_ rev: Int, _ from: Int, _ to: Int, _ gap: Int) -> Void
    /// Delete top-level blocks `from..<to`, checked by the editor as a move is.
    let onDelete: (_ rev: Int, _ from: Int, _ to: Int) -> Void
    /// Set by ⌃⌘O to put keyboard focus in the list; the panel clears it once it has.
    @Binding var focusRequested: Bool
    /// Reports whether the list holds keyboard focus.
    let onFocusChange: (Bool) -> Void
    /// Edit → Undo / Redo (⌘Z, ⇧⌘Z) with keyboard focus in the list, which is outside the web
    /// view's responder chain: without these the menu items are greyed out and the keys do
    /// nothing. nil when there is nothing to undo or redo, which greys the item.
    let onUndo: (() -> Void)?
    let onRedo: (() -> Void)?

    @FocusState private var listFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    /// ⌘ is down: a selected heading row tints the section a ⌘-drag would carry.
    @State private var commandHeld = false
    @State private var flagsMonitor: Any?

    /// The editor's section tint (`#block-grip-tint` in editor.html).
    static let sectionTint = Color.amberWash(.faint)

    /// The editor grip's glyphs, so a row's marker is the one beside its block in the editor.
    /// A copy of `blockGlyphSVG`'s shapes in block-grip.js; `OutlineModelTests` fails if the two differ.
    nonisolated static let glyphShapes: [String: String] = [
        "image": #"<rect x="1" y="2.5" width="12" height="9" rx="1.5"/><path d="M1.5 10.5l3.5-3.5 2.5 2.5 2-2 3 3"/>"#,
        "gallery": #"<rect x="4" y="1" width="9" height="8" rx="1.3"/><path d="M4 4H2.3A1.3 1.3 0 0 0 1 5.3v6.4A1.3 1.3 0 0 0 2.3 13h6.4a1.3 1.3 0 0 0 1.3-1.3V9"/>"#,
        "embed": #"<rect x="1" y="2.5" width="12" height="9" rx="1.5"/><path d="M5.8 5.2v3.6L8.8 7z" fill="currentColor"/>"#,
        "table": #"<rect x="1" y="1.5" width="12" height="11" rx="1.3"/><path d="M5 1.5v11M9 1.5v11M1 5.2h12M1 8.8h12"/>"#,
        "columns": #"<rect x="1" y="1.5" width="5.2" height="11" rx="1.2"/><rect x="7.8" y="1.5" width="5.2" height="11" rx="1.2"/>"#,
        "group": #"<path d="M3.5 1.5h-2v11h2M10.5 1.5h2v11h-2"/><rect x="4.5" y="4.5" width="5" height="5" rx="0.8"/>"#,
        "buttons": #"<rect x="1" y="4" width="12" height="6" rx="2"/><path d="M4.5 7h5"/>"#,
        "chevron": #"<path d="M5 3.5L8.5 7 5 10.5"/>"#,
        "accordion": #"<path d="M1.5 2.5l1.5 1.5-1.5 1.5M5.5 4h7M1.5 8.5l1.5 1.5-1.5 1.5M5.5 10h7"/>"#,
        "tabs": #"<rect x="1" y="4.5" width="12" height="8" rx="1.2"/><path d="M1.6 4.5V2.8a1 1 0 0 1 1-1h3a1 1 0 0 1 1 1v1.7"/>"#,
        "synced": #"<path d="M2.6 6a4.5 4.5 0 0 1 8-2.4M11.4 8a4.5 4.5 0 0 1-8 2.4"/><path d="M10.9 1.3v2.6H8.3M3.1 12.7v-2.6h2.6"/>"#,
        "html": #"<path d="M5 3.5L1.8 7 5 10.5M9 3.5L12.2 7 9 10.5"/>"#,
        "quote": #"<path d="M2 2v10M5.5 4.5h6.5M5.5 7h6.5M5.5 9.5h4"/>"#,
        "block": #"<rect x="1.5" y="1.5" width="11" height="11" rx="2" stroke-dasharray="2.2 1.8"/>"#,
        "shortcode": #"<path d="M4.5 1.5H2v11h2.5M9.5 1.5H12v11H9.5M8.3 4L5.7 10"/>"#,
        "plugin": #"<path d="M5 1.5v3M9 1.5v3M3 4.5h8v2.5a4 4 0 0 1-8 0zM7 11v1.8"/>"#,
    ]

    /// `blockGlyphSVG`'s document for a glyph (an unknown one draws `html`, as there), with the
    /// namespace NSImage needs.
    nonisolated static func glyphSVG(_ value: String, strokeWidth: CGFloat = 1.3) -> String {
        #"<svg xmlns="http://www.w3.org/2000/svg" width="13" height="13" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="\#(strokeWidth)" "#
            + #"stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">"# + (glyphShapes[value] ?? glyphShapes["html"]!) + "</svg>"
    }

    /// The row text's size: the List's body font.
    nonisolated static let rowTextSize: CGFloat = 13

    /// The grip's line weight in points: 1.3 viewBox units drawn at 13pt.
    nonisolated static let gripStroke: CGFloat = 1.3 * 13 / 14

    /// A glyph's size: the grip's 13pt, the size of the row's text.
    nonisolated static func glyphSize(capHeight: CGFloat) -> CGFloat {
        rowTextSize
    }

    /// The stroke, in viewBox units, that draws `gripStroke` points at `glyphSize`.
    nonisolated static func glyphStrokeUnits(capHeight: CGFloat) -> CGFloat {
        gripStroke * 14 / glyphSize(capHeight: capHeight)
    }

    /// How far to draw the glyph down from where a Text puts it (standing on the baseline), so
    /// its middle is the middle of the row's capitals and it reaches as far above them as below
    /// the baseline. Applied as `.offset`, not `.baselineOffset`: measured in the app, a baseline
    /// offset moved the image only part of the way, leaving it about 0.75pt high.
    nonisolated static func glyphDrop(capHeight: CGFloat) -> CGFloat {
        (glyphSize(capHeight: capHeight) - capHeight) / 2
    }

    nonisolated static let rowCapHeight = NSFont.systemFont(ofSize: rowTextSize).capHeight

    /// Built once per glyph: a template image, so it takes the row's ink like text does.
    private static var glyphImages: [String: NSImage] = [:]

    static func glyphImage(_ value: String) -> NSImage {
        if let image = glyphImages[value] { return image }
        let image = NSImage(data: Data(glyphSVG(value, strokeWidth: glyphStrokeUnits(capHeight: rowCapHeight)).utf8)) ?? NSImage()
        let side = glyphSize(capHeight: rowCapHeight)
        image.size = NSSize(width: side, height: side)
        image.isTemplate = true
        glyphImages[value] = image
        return image
    }

    /// How far to raise a text mark whose design dips below the baseline (the pilcrow's stem,
    /// the braces' tails), so its middle is the middle of the row's capitals, as the glyphs'
    /// is. Measured from the mark's outline in the font the Outline draws it in. The row centres
    /// the mark's line box on the label's, so a smaller mark's baseline sits higher; that is
    /// allowed for. Every other mark sits as text does: • and — at the lowercase middle, the
    /// small capitals and `1.` on the baseline.
    nonisolated static func textMarkerLift(_ value: String) -> CGFloat {
        guard value == "¶" || value == "{}" else { return 0 }
        let size = textMarkerStyle(value).size
        let mark = NSFont.systemFont(ofSize: size, weight: .semibold)
        let label = NSFont.systemFont(ofSize: rowTextSize)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: value, attributes: [.font: mark]))
        let ink = CTLineGetImageBounds(line, nil)
        // A line box's middle above its baseline is (ascender + descender) / 2.
        let baselineShift = (label.ascender + label.descender) / 2 - (mark.ascender + mark.descender) / 2
        return rowCapHeight / 2 - (baselineShift + ink.midY)
    }

    /// How the grip sets a text marker (`_gripMarkClass` in block-grip.js and the
    /// `.block-grip-mark-*` rules in editor.html): the system font, semibold, 11pt; ¶ 13pt;
    /// • 16pt; ” 19pt, 3pt lower; a heading level or `pre` 13pt in small capitals.
    nonisolated static func textMarkerStyle(_ value: String) -> (size: CGFloat, smallCaps: Bool, tracking: CGFloat, drop: CGFloat) {
        switch value {
        case "¶": return (13, false, 0, 0)
        case "•": return (16, false, 0, 0)
        case "”": return (19, false, 0, 3)
        case "pre": return (13, true, 13 * 0.04, 0)
        default:
            if value.count == 2, value.first == "h", value.last?.isNumber == true { return (13, true, 13 * 0.04, 0) }
            return (11, false, 11 * 0.02, 0)
        }
    }

    /// The fixed white a row's text and marker take, or nil for the system's dynamic style.
    /// The List's drag image redraws the dragged row as unselected, and resolves AppKit's dynamic
    /// colours in the light appearance: in dark that is near-black on the dark list. SwiftUI's own
    /// colour scheme is still dark there, so dark rows take their ink from it, at the system's
    /// dark label levels (85% / 55%, raised under Increase Contrast). Light keeps the dynamic
    /// styles, whose redraw comes out dark as wanted. A selected row has the same ink as any
    /// other: Quill draws its selection as a pale wash (`ListSelectionBackground`), not the
    /// system's solid fill with white text.
    nonisolated static func fixedInkOpacity(dark: Bool, increasedContrast: Bool, secondary: Bool) -> Double? {
        guard dark else { return nil }
        switch secondary {
        case false: return increasedContrast ? 1 : 0.85
        case true: return increasedContrast ? 0.75 : 0.55
        }
    }

    /// The bar beside the caret's row, except on the selected row: there the selection already
    /// shows the place.
    nonisolated static func showsCurrentBar(isCurrent: Bool, isSelected: Bool) -> Bool {
        isCurrent && !isSelected
    }

    /// Whether the list's selection is stale and goes: yes when it is on another block than the
    /// caret's (`current`) and the list does not have keyboard focus — after a click in the
    /// editor, or Esc after arrowing — so a grey row is not left beside the current-row bar.
    /// With focus in the list the selection is the user's (arrow keys, a move, an undo) and stays.
    /// Coming back to the list selects the caret's row (`selectCurrentRowIfNone`).
    nonisolated static func caretMoveClearsSelection(selectedTopIndex: Int?, current: Int, listFocused: Bool) -> Bool {
        guard let selectedTopIndex, !listFocused, current >= 0 else { return false }
        return selectedTopIndex != current
    }

    /// What a pending ⌃⌘O focus request does: taken when there are rows, kept while the post is
    /// still loading, and dropped when the loaded post has nothing to list. Kept, it would fire
    /// when the first heading appears and take keyboard focus from the editor mid-typing.
    nonisolated static func focusRequestOutcome(requested: Bool, hasRows: Bool, settled: Bool) -> (focus: Bool, keep: Bool) {
        guard requested else { return (false, false) }
        if hasRows { return (true, false) }
        return (false, !settled)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        // With a List, the inspector shows the sidebar's material. In light that matches Post
        // Settings; in dark Post Settings sits on #1E1E1E while the material reads
        // wallpaper-tinted, so dark paints the window background (measured equal to Post
        // Settings). Light must not: there windowBackgroundColor is white, not the inspector grey.
        .background(colorScheme == .dark ? Color(nsColor: .windowBackgroundColor) : Color.clear)
        // On the root, not the List, which is removed whenever there is nothing to list: a
        // handler there would never see its own focus end, or a request it cannot take.
        .onChange(of: listFocused) {
            onFocusChange(listFocused)
            if listFocused { selectCurrentRowIfNone() } else { clearStaleSelection() }
        }
        .onChange(of: current) { clearStaleSelection() }
        .onChange(of: focusRequested, initial: true) { takeRequestedFocus() }
        .onChange(of: rows.isEmpty) { takeRequestedFocus() }
        .onChange(of: isLoading || snapshot == nil) { takeRequestedFocus() }
        // Installed only while the pane is shown. A ⌘ released in another app never reaches
        // Quill, so leaving or coming back re-reads the key instead of trusting the last event.
        .onChange(of: isOpen, initial: true) { isOpen ? watchCommandKey() : stopWatchingCommandKey() }
        .onDisappear { stopWatchingCommandKey() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in commandHeld = false }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            commandHeld = NSEvent.modifierFlags.contains(.command)
        }
        // A local monitor misses the events of AppKit's own tracking loops: a ⌘ released during
        // a context menu (or a drag, re-read in moveRow) would leave the tint on.
        .onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)) { _ in
            commandHeld = NSEvent.modifierFlags.contains(.command)
        }
    }

    private func watchCommandKey() {
        stopWatchingCommandKey()
        commandHeld = NSEvent.modifierFlags.contains(.command)
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
            MainActor.assumeIsolated { commandHeld = event.modifierFlags.contains(.command) }
            return event
        }
    }

    private func stopWatchingCommandKey() {
        if let flagsMonitor { NSEvent.removeMonitor(flagsMonitor) }
        flagsMonitor = nil
        commandHeld = false
    }

    /// The rows ⌘ tints: the selected heading's section, while the list has focus.
    private var tintedRowIDs: Set<OutlineRow.ID> {
        guard commandHeld, listFocused, let selection, let row = rows.first(where: { $0.id == selection }) else { return [] }
        return OutlineGeometry.sectionRowIDs(for: row, in: rows)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Outline").font(.headline)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var content: some View {
        if isLoading || snapshot == nil {
            Spacer(minLength: 0)
        } else if snapshot?.codeView == true {
            // The visual editor is hidden, so no row could reveal or move its block: say so
            // rather than list rows that select, drag and do nothing.
            Text(Self.codeViewMessage)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
        } else {
            list
        }
    }

    nonisolated static let codeViewMessage = "The outline isn't available in code view."

    /// Rows the list can act on: none while loading or in code view.
    private var hasActionableRows: Bool {
        !rows.isEmpty && snapshot?.codeView != true
    }

    private var list: some View {
        let tinted = tintedRowIDs
        return List(selection: $selection) {
            ForEach(rows) { row in
                rowView(row)
                    .tag(row.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(ListSelectionBackground(isSelected: row.id == selection,
                                                               underlay: tinted.contains(row.id) ? Self.sectionTint : .clear))
            }
            .onMove { offsets, destination in moveRow(offsets, to: destination) }
        }
        .listStyle(.inset)
        // The inset style paints an opaque white page; the pane sits on the inspector's own
        // background, as Post Settings and Evaluate do.
        .scrollContentBackground(.hidden)
        .focused($listFocused)
        .contextMenu(forSelectionType: OutlineRow.ID.self) { ids in
            if let id = ids.first, let row = rows.first(where: { $0.id == id }) {
                rowMenu(row)
            }
        } primaryAction: { ids in
            // Double-click or Return: go there and keep typing in the editor.
            guard let id = ids.first, let row = rows.first(where: { $0.id == id }) else { return }
            onReveal(row, true)
        }
        .onExitCommand { onEscape() }
        // ⌫ and ⌦ delete the selected row's block, never its section: that takes the menu.
        .onDeleteCommand { deleteSelected() }
        .onCommand(Selector(("undo:")), perform: onUndo)
        .onCommand(Selector(("redo:")), perform: onRedo)
        // ⌃⌘↑/↓ and ⇧⌃⌘↑/↓ are Edit menu commands. One that reaches the list is a disabled
        // Move Section (a non-heading row selected), and the List would read it as an arrow and
        // move the selection: a second press could then land on a heading and move its section.
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            guard press.modifiers.contains(.command), press.modifiers.contains(.control) else { return .ignored }
            NSSound.beep()
            return .handled
        }
    }

    // MARK: Moving

    private func moveTarget(_ row: OutlineRow, up: Bool) -> (rev: Int, from: Int, to: Int, gap: Int)? {
        guard let snapshot, !isLoading else { return nil }
        return OutlineGeometry.moveTarget(row, snapshot, up: up)
    }

    private func move(_ row: OutlineRow, up: Bool) {
        guard let target = moveTarget(row, up: up) else { NSSound.beep(); return }
        onMove(target.rev, target.from, target.to, target.gap)
    }

    private func sectionMoveTarget(_ row: OutlineRow, up: Bool) -> (rev: Int, from: Int, to: Int, gap: Int)? {
        guard let snapshot, !isLoading else { return nil }
        return OutlineGeometry.sectionMoveTarget(row, snapshot, up: up)
    }

    private func moveSection(_ row: OutlineRow, up: Bool) {
        guard let target = sectionMoveTarget(row, up: up) else { NSSound.beep(); return }
        onMove(target.rev, target.from, target.to, target.gap)
    }

    // MARK: Deleting

    private func deleteTarget(_ row: OutlineRow, section: Bool) -> (rev: Int, from: Int, to: Int)? {
        guard let snapshot, !isLoading else { return nil }
        return section ? OutlineGeometry.sectionDeleteTarget(row, snapshot) : OutlineGeometry.deleteTarget(row, snapshot)
    }

    private func delete(_ row: OutlineRow, section: Bool) {
        guard let target = deleteTarget(row, section: section) else { NSSound.beep(); return }
        onDelete(target.rev, target.from, target.to)
    }

    private func deleteSelected() {
        guard let row = rows.first(where: { $0.id == selection }) else { NSSound.beep(); return }
        delete(row, section: false)
    }

    @ViewBuilder
    private func rowMenu(_ row: OutlineRow) -> some View {
        Button("Go to Block") { onReveal(row, true) }
        Divider()
        Button("Move Block Up") { move(row, up: true) }
            .disabled(moveTarget(row, up: true) == nil)
        Button("Move Block Down") { move(row, up: false) }
            .disabled(moveTarget(row, up: false) == nil)
        if row.level != nil {
            Divider()
            Button("Move Section Up") { moveSection(row, up: true) }
                .disabled(sectionMoveTarget(row, up: true) == nil)
            Button("Move Section Down") { moveSection(row, up: false) }
                .disabled(sectionMoveTarget(row, up: false) == nil)
        }
        Divider()
        Button("Delete Block") { delete(row, section: false) }
            .disabled(deleteTarget(row, section: false) == nil)
        if row.level != nil {
            Button(OutlineGeometry.sectionDeleteTitle(row)) { delete(row, section: true) }
                .disabled(deleteTarget(row, section: true) == nil)
        }
    }

    /// The List's own reorder drags one row. ⌘ held at the drop makes a heading row carry its
    /// section, as on the editor's grip; the next snapshot redraws the list.
    private func moveRow(_ offsets: IndexSet, to destination: Int) {
        let command = NSEvent.modifierFlags.contains(.command)
        commandHeld = command
        guard let offset = offsets.first, offsets.count == 1, let snapshot, !isLoading,
              let target = OutlineGeometry.dragMove(row: rows[offset], destination: destination, command: command, rows: rows, snapshot: snapshot) else { return }
        onMove(target.rev, target.from, target.to, target.gap)
    }

    private func takeRequestedFocus() {
        let outcome = Self.focusRequestOutcome(requested: focusRequested, hasRows: hasActionableRows, settled: !isLoading && snapshot != nil)
        if !outcome.keep && focusRequested { focusRequested = false }
        guard outcome.focus else { return }
        listFocused = true
        selectCurrentRowIfNone()
    }

    /// Drops a selection left on another block than the caret's once the list has lost focus
    /// (Esc after arrowing, or a click in the editor), so only the current-row bar remains.
    private func clearStaleSelection() {
        let selectedTopIndex = rows.first { $0.id == selection }?.topIndex
        if Self.caretMoveClearsSelection(selectedTopIndex: selectedTopIndex, current: current, listFocused: listFocused) {
            selection = nil
        }
    }

    /// Keyboard focus arriving in the list starts from the caret's row, not the top.
    private func selectCurrentRowIfNone() {
        if selection == nil { selection = rows.first { $0.topIndex == current }?.id ?? rows.first?.id }
    }

    private func isCurrent(_ row: OutlineRow) -> Bool {
        row.topIndex == current
    }

    private func rowView(_ row: OutlineRow) -> some View {
        HStack(spacing: 6) {
            blockLabel(row)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(alignment: .leading) {
            if Self.showsCurrentBar(isCurrent: isCurrent(row), isSelected: row.id == selection) {
                Capsule()
                    .fill(Color.accentLine)
                    .frame(width: 3)
                    .padding(.vertical, 1)
                    .offset(x: -8)
                    .accessibilityHidden(true)
            }
        }
        // Simultaneous, so the List still selects the row: a click selects and reveals,
        // leaving keyboard focus in the list.
        .simultaneousGesture(TapGesture().onEnded { onReveal(row, false) })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityText(row).label)
        .accessibilityValue(Self.accessibilityText(row).value)
        .accessibilityAction(named: "Go to") { onReveal(row, true) }
        .accessibilityAction(named: "Move Up") { move(row, up: true) }
        .accessibilityAction(named: "Move Down") { move(row, up: false) }
        .accessibilityAction(named: "Delete") { delete(row, section: false) }
        .modifier(SectionActions(enabled: row.level != nil, up: { moveSection(row, up: true) }, down: { moveSection(row, up: false) },
                                 delete: deleteTarget(row, section: true) == nil ? nil : { delete(row, section: true) }))
    }

    /// What VoiceOver reads: a heading's text, with its level as the value (once, not also in
    /// the label); any other block's type, then its text.
    nonisolated static func accessibilityText(_ row: OutlineRow) -> (label: String, value: String) {
        if let level = row.level { return (row.title.isEmpty ? "Empty heading" : row.title, "Heading \(level)") }
        return (row.title.isEmpty ? row.marker.label : "\(row.marker.label), \(row.title)", "")
    }

    @ViewBuilder
    private func blockLabel(_ row: OutlineRow) -> some View {
        let marker = row.marker
        Group {
            if marker.kind == "text" {
                let style = Self.textMarkerStyle(marker.value)
                let font = Font.system(size: style.size, weight: .semibold)
                Text(marker.value)
                    .font(style.smallCaps ? font.smallCaps() : font)
                    .tracking(style.tracking)
                    .offset(y: style.drop - Self.textMarkerLift(marker.value))
            } else {
                // Text, not a bare Image: the drag image redraws text in the unselected style,
                // but keeps an image's selected (white) tint, so it vanished there.
                Text(Image(nsImage: Self.glyphImage(marker.value)))
                    .font(.system(size: Self.rowTextSize))
                    .offset(y: Self.glyphDrop(capHeight: Self.rowCapHeight))
            }
        }
        .modifier(RowInk(secondary: true))
        // Fixed, so the 19pt ” leaves its row the height of the others.
        .fixedSize()
        .frame(width: 22, height: 14, alignment: .center)
        RowLabel(label: OutlineGeometry.rowLabel(row), semibold: row.level != nil)
    }

    private var footer: some View {
        Text(countLabel)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var countLabel: String {
        guard !isLoading, let snapshot, !snapshot.codeView else { return " " }
        let n = rows.count
        return n == 1 ? "1 Block" : "\(n) Blocks"
    }
}

/// VoiceOver's Move Section Up / Move Section Down on heading rows, and Delete Section on those
/// with a section to delete (nil `delete`), as the right-click menu enables it.
private struct SectionActions: ViewModifier {
    let enabled: Bool
    let up: () -> Void
    let down: () -> Void
    let delete: (() -> Void)?

    func body(content: Content) -> some View {
        if enabled, let delete {
            content
                .accessibilityAction(named: "Move Section Up", up)
                .accessibilityAction(named: "Move Section Down", down)
                .accessibilityAction(named: "Delete Section", delete)
        } else if enabled {
            content
                .accessibilityAction(named: "Move Section Up", up)
                .accessibilityAction(named: "Move Section Down", down)
        } else {
            content
        }
    }
}

/// A row's ink. See `OutlinePanel.fixedInkOpacity`.
private struct RowInkReader {
    let colorScheme: ColorScheme
    let contrast: ColorSchemeContrast

    func style(secondary: Bool) -> AnyShapeStyle {
        if let opacity = OutlinePanel.fixedInkOpacity(dark: colorScheme == .dark, increasedContrast: contrast == .increased,
                                                      secondary: secondary) {
            return AnyShapeStyle(Color.white.opacity(opacity))
        }
        return secondary ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }
}

/// A row marker's ink.
private struct RowInk: ViewModifier {
    let secondary: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.foregroundStyle(RowInkReader(colorScheme: colorScheme, contrast: contrast).style(secondary: secondary))
    }
}

/// A heading's text, semibold, as the list's landmarks; any other row its block's type.
private struct RowLabel: View {
    let label: String
    let semibold: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Text(label)
            .fontWeight(semibold ? .semibold : .regular)
            .foregroundStyle(RowInkReader(colorScheme: colorScheme, contrast: contrast).style(secondary: false))
            .lineLimit(1)
            .truncationMode(.tail)
    }
}
