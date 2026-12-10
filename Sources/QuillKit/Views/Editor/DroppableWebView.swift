import AppKit
import WebKit

/// WKWebView subclass that intercepts image file drops from Finder,
/// forwards the file URLs to Swift for upload, and shows a visual
/// drop overlay inside the web content while dragging.
public final class DroppableWebView: WKWebView {
    public var onImageFilesDropped: (([URL]) -> Void)?
    public var onDropRejected: ((String) -> Void)?
    public var onAIOperation: ((AIWritingOperation) -> Void)?
    public var aiEnabled: Bool = false
    public var hasTextSelection: Bool = false
    private var commandKeyMonitor: Any?

    // Covers the common image UTIs; "public.image" catches anything else
    private static let imageUTIs: [String] = [
        "public.png", "public.jpeg", "com.compuserve.gif",
        "org.webmproject.webp", "public.heic", "public.tiff", "public.image",
    ]

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL])
    }

    // MARK: - NSDraggingDestination

    public override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard hasImageFiles(sender) else { return super.draggingEntered(sender) }
        showOverlay(true)
        return .copy
    }

    public override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard hasImageFiles(sender) else { return super.draggingUpdated(sender) }
        return .copy
    }

    public override func draggingExited(_ sender: NSDraggingInfo?) {
        showOverlay(false)
        super.draggingExited(sender)
    }

    public override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        showOverlay(false)
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingContentsConformToTypes: Self.imageUTIs
        ]
        guard
            let urls = sender.draggingPasteboard
                .readObjects(forClasses: [NSURL.self], options: options) as? [URL],
            !urls.isEmpty
        else { return super.performDragOperation(sender) }

        evaluateJavaScript("window.isInFootnote?.() ?? false") { [weak self] result, _ in
            if result as? Bool == true {
                self?.onDropRejected?("Images can't be inserted in footnotes")
                return
            }
            self?.onImageFilesDropped?(urls)
        }
        return true
    }

    // MARK: - Context menu

    // rightMouseDown pops up our own menu directly so that
    // allowsContextMenuPlugIns = false is respected. WebKit's own menu-show
    // path (via super.rightMouseDown) does not honour that flag, which caused
    // AutoFill/Services to leak through.
    public override func rightMouseDown(with event: NSEvent) {
        // Cut, Copy and Paste have no target and validate against the first responder, so with focus
        // elsewhere (the sidebar) the menu offered them greyed out (2026-12-09 #13).
        if window?.firstResponder !== self { window?.makeFirstResponder(self) }
        let point = convert(event.locationInWindow, from: nil)
        // Query both spell context AND ProseMirror selection state in one JS call.
        // The browser's hasTextSelection property can be stale for table cell
        // selections and reversed selections — checking editor.state.selection
        // directly is authoritative.
        let js = """
        (function() {
            var sc = window.spellContextAtPoint?.(\(point.x), \(point.y)) || null;
            var ed = window._tiptapEditor;
            var sel = ed?.state?.selection;
            var hasSel = sel ? (sel.to - sel.from >= 10) : false;
            if (!hasSel && sel && ed) {
                var ns = window.getSelection();
                hasSel = !!(ns && !ns.isCollapsed && ns.toString().length >= 10);
            }
            if (!hasSel && sel && ed && sel.from !== sel.to) {
                var $f = ed.state.doc.resolve(sel.from);
                for (var d = $f.depth; d > 0; d--) {
                    var n = $f.node(d).type.name;
                    if (n === 'table' || n === 'bulletList' || n === 'orderedList') {
                        hasSel = true;
                        break;
                    }
                }
            }
            var inFn = false;
            if (sel) {
                var $f = ed.state.doc.resolve(sel.from);
                for (var d2 = $f.depth; d2 > 0; d2--) {
                    var nn = $f.node(d2).type.name;
                    if (nn === 'footnoteItem' || nn === 'footnotesList') { inFn = true; break; }
                }
            }
            return { spellContext: sc, hasSelection: hasSel, inFootnote: inFn };
        })()
        """
        evaluateJavaScript(js) { [weak self] result, _ in
            guard let self else { return }
            let dict = result as? [String: Any]
            let spellCtx = SpellContext(dict?["spellContext"])
            let hasSelNow = dict?["hasSelection"] as? Bool ?? self.hasTextSelection
            let inFootnote = dict?["inFootnote"] as? Bool ?? false
            NSMenu.popUpContextMenu(self.buildContextMenu(spellContext: spellCtx, hasSelection: hasSelNow, inFootnote: inFootnote), with: event, for: self)
        }
    }

    // willOpenMenu is kept as a fallback for non-rightMouseDown code paths
    // (e.g. accessibility). allowsContextMenuPlugIns = false is set here too.
    public override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        menu.allowsContextMenuPlugIns = false
    }

    private func buildContextMenu(spellContext: SpellContext? = nil, hasSelection: Bool? = nil, inFootnote: Bool = false) -> NSMenu {
        let menu = NSMenu()
        menu.allowsContextMenuPlugIns = false

        if let sc = spellContext {
            let suggestions = spellingSuggestions(for: sc.word)
            if suggestions.isEmpty {
                let item = NSMenuItem(title: "No Suggestions", action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            } else {
                for suggestion in suggestions {
                    let item = NSMenuItem(title: suggestion, action: #selector(applySpellingSuggestion(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = SpellReplacement(from: sc.from, to: sc.to, suggestion: suggestion)
                    menu.addItem(item)
                }
            }
            menu.addItem(.separator())
        }

        menu.items += [
            NSMenuItem(title: "Cut",   action: NSSelectorFromString("cut:"),   keyEquivalent: ""),
            NSMenuItem(title: "Copy",  action: NSSelectorFromString("copy:"),  keyEquivalent: ""),
            NSMenuItem(title: "Paste", action: NSSelectorFromString("paste:"), keyEquivalent: ""),
        ]
        let showAI = aiEnabled && !inFootnote && (hasSelection ?? hasTextSelection)
        if showAI {
            menu.addItem(.separator())
            let aiActions: [(String, Selector)?] = [
                ("Make Longer",  #selector(aiMakeLonger)),
                ("Make Shorter", #selector(aiMakeShorter)),
                ("Rephrase", #selector(aiRephrase)),
                ("Fix Spelling & Grammar", #selector(aiFixSpelling)),
                nil,
                ("Convert to Table", #selector(aiConvertToTable)),
                ("Convert to List",  #selector(aiConvertToList)),
            ]
            for action in aiActions {
                guard let (title, sel) = action else { menu.addItem(.separator()); continue }
                let item = NSMenuItem(title: title, action: sel, keyEquivalent: "")
                item.target = self
                menu.addItem(item)
            }
        }
        return menu
    }

    // MARK: - AI menu actions

    @objc private func aiMakeLonger()      { onAIOperation?(.makeLonger) }
    @objc private func aiMakeShorter()     { onAIOperation?(.makeShorter) }
    @objc private func aiRephrase()        { onAIOperation?(.rephrase) }
    @objc private func aiFixSpelling()     { onAIOperation?(.fixSpelling) }
    @objc private func aiConvertToTable()  { onAIOperation?(.convertToTable) }
    @objc private func aiConvertToList()   { onAIOperation?(.convertToList) }
    @objc private func applySpellingSuggestion(_ sender: NSMenuItem) {
        guard let r = sender.representedObject as? SpellReplacement,
              let json = String(data: (try? JSONEncoder().encode(r.suggestion)) ?? Data(), encoding: .utf8)
        else { return }
        evaluateJavaScript("window.replaceSpellError?.(\(r.from), \(r.to), \(json))", completionHandler: nil)
    }

    // MARK: - Helpers

    private func spellingSuggestions(for word: String) -> [String] {
        let tag = NSSpellChecker.uniqueSpellDocumentTag()
        defer { NSSpellChecker.shared.closeSpellDocument(withTag: tag) }
        return Array(
            (NSSpellChecker.shared.guesses(
                forWordRange: NSRange(location: 0, length: (word as NSString).length),
                in: word, language: nil,
                inSpellDocumentWithTag: tag
            ) ?? []).prefix(8)
        )
    }

    private func hasImageFiles(_ sender: NSDraggingInfo) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingContentsConformToTypes: Self.imageUTIs
        ]
        return sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: options)
    }

    // ⌘ is the section-drag key, and key events reach the page only while it has focus: docs/editor-gotchas.md.
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let monitor = commandKeyMonitor {
            NSEvent.removeMonitor(monitor)
            commandKeyMonitor = nil
        }
        guard window != nil else { return }
        commandKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            MainActor.assumeIsolated { self?.forwardCommandKey(event) }
            return event
        }
    }

    // Sent on every change: a ⌘ released in another app never reaches Quill, so a cached state would go stale.
    private func forwardCommandKey(_ event: NSEvent) {
        guard event.window === window else { return }
        evaluateJavaScript("window.setSectionKey?.(\(event.modifierFlags.contains(.command)))", completionHandler: nil)
    }

    isolated deinit {
        if let monitor = commandKeyMonitor { NSEvent.removeMonitor(monitor) }
    }

    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        evaluateJavaScript("window.setDarkMode?.(\(isDark))", completionHandler: nil)
    }

    private func showOverlay(_ visible: Bool) {
        let js = visible ? "window.showDropOverlay?.()" : "window.hideDropOverlay?.()"
        evaluateJavaScript(js, completionHandler: nil)
    }
}

private struct SpellContext {
    let word: String
    let from: Int
    let to: Int

    init?(_ result: Any?) {
        guard
            let map = result as? [String: Any],
            let word = map["word"] as? String,
            let from = map["from"] as? NSNumber,
            let to   = map["to"]   as? NSNumber
        else { return nil }
        self.word = word
        self.from = from.intValue
        self.to   = to.intValue
    }
}

private final class SpellReplacement: NSObject {
    let from: Int
    let to: Int
    let suggestion: String
    init(from: Int, to: Int, suggestion: String) {
        self.from = from; self.to = to; self.suggestion = suggestion
    }
}
