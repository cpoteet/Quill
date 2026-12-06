import AppKit
import SwiftUI

/// A selected row's background in Quill's own lists (the sidebar's posts, the Media filters, the
/// Outline): a soft amber wash with the text left in its normal colour, in place of the system's
/// solid fill and white text. `TableProbe` turns the system highlight off on the row's own table
/// and reports whether that table holds keyboard focus in the key window, the same test AppKit
/// uses for an emphasized selection: amber then, the system's unfocused grey otherwise.
struct ListSelectionBackground: View {
    let isSelected: Bool
    /// Painted under the selection, for a row tinted for another reason (the Outline's ⌘ section).
    var underlay: Color = .clear
    var cornerRadius: CGFloat = 6
    var horizontalInset: CGFloat = 10

    @State private var emphasized = false

    var body: some View {
        ZStack {
            underlay
            if isSelected {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Self.fill(emphasized: emphasized))
                    .padding(.horizontal, horizontalInset)
            }
        }
        .background(TableProbe(emphasized: $emphasized))
    }

    static func fill(emphasized: Bool) -> Color {
        emphasized ? Color.amberWash(.selection) : Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
    }
}

/// Lives in a row's background, so the table it walks up to is that row's own and never another
/// list in the window. Focus comes from AppKit, not `@FocusState`: the sidebar hands focus to its
/// table with `makeFirstResponder` (the WKWebView keeps it across a row click), which SwiftUI's
/// focus state never hears about.
private struct TableProbe: NSViewRepresentable {
    @Binding var emphasized: Bool

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.report = { value in
            if emphasized != value { emphasized = value }
        }
        return probe
    }

    func updateNSView(_ nsView: Probe, context: Context) {
        nsView.report = { value in
            if emphasized != value { emphasized = value }
        }
        nsView.attach()
    }

    final class Probe: NSView {
        var report: ((Bool) -> Void)?
        private weak var table: NSTableView?
        private var responderObservation: NSKeyValueObservation?
        private var tokens: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            detach()
            attach()
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func attach() {
            // After the current layout pass: a row being created is not in its table yet.
            DispatchQueue.main.async { [weak self] in
                guard let self, let window = self.window else { return }
                var view = self.superview
                while let current = view, !(current is NSTableView) { view = current.superview }
                guard let table = view as? NSTableView else { return }
                if table.selectionHighlightStyle != .none { table.selectionHighlightStyle = .none }
                if self.table !== table || self.responderObservation == nil {
                    self.detach()
                    self.table = table
                    self.responderObservation = window.observe(\.firstResponder) { [weak self] _, _ in
                        MainActor.assumeIsolated { self?.update() }
                    }
                    let center = NotificationCenter.default
                    for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                        self.tokens.append(center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                            MainActor.assumeIsolated { self?.update() }
                        })
                    }
                }
                self.update()
            }
        }

        private func update() {
            guard let table, let window = table.window else { report?(false); return }
            let responder = window.firstResponder as? NSView
            let focused = responder != nil && (responder === table || responder!.isDescendant(of: table))
            report?(focused && window.isKeyWindow)
        }

        private func detach() {
            responderObservation?.invalidate()
            responderObservation = nil
            tokens.forEach(NotificationCenter.default.removeObserver)
            tokens.removeAll()
        }

        isolated deinit {
            responderObservation?.invalidate()
            tokens.forEach(NotificationCenter.default.removeObserver)
        }
    }
}
