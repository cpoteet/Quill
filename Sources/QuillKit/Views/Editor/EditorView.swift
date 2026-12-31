import SwiftUI
import WebKit

/// Lets the view that owns an `EditorView` call into its coordinator.
@MainActor
public final class EditorHandle {
    weak var coordinator: EditorCoordinator?
    /// A closed editor, kept until its owner has flushed the last typing out of it.
    var dismantled: (webView: DroppableWebView, coordinator: EditorCoordinator)?

    public init() {}

    func releaseDismantled() {
        dismantled?.coordinator.releaseCallbacks()
        dismantled = nil
    }

    func flushPendingContent() async {
        await coordinator?.flushPendingContent()
    }

    func insertImage(url: String, mediaId: Int, alt: String, width: Int?) {
        coordinator?.insertImage(url: url, mediaId: mediaId, alt: alt, width: width)
    }
}

/// What SwiftUI hosts: it sometimes keeps a removed host for good, and then keeps this, not a web process.
public final class EditorContainerView: NSView {
    private(set) weak var webView: DroppableWebView?

    init(_ webView: DroppableWebView) {
        self.webView = webView
        super.init(frame: .zero)
        webView.autoresizingMask = [.width, .height]
        addSubview(webView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

public struct EditorView: NSViewRepresentable {
    var handle: EditorHandle?
    @Binding var html: String
    var footnotes: String
    var baselineHTML: String
    var baselineFootnotes: String
    var bodyDirty: Bool
    @Binding var contentSyncPending: Bool
    var onContentChange: (String) -> Void
    var onEditorReady: (() -> Void)?
    var onInsertImage: (() -> Void)?
    var onInsertGallery: ((GalleryEdit?) -> Void)?
    var onCustomHTML: ((CustomHTMLRequest) -> Void)?
    var onImageFilesDropped: (([URL]) -> Void)?
    var onDropRejected: ((String) -> Void)?
    var onSearchLinks: ((String) async throws -> [LinkSearchResult])?
    var onRequestMediaSizes: ((Int) async -> WPMedia?)?
    var onRequestSyncedPatterns: (([Int]) async -> [Int: SyncedPatternResult])?
    var onOpenSyncedPattern: ((Int) -> Void)?
    var onSelectionChanged: ((CGRect?) -> Void)?
    var onStatsChanged: ((Int, Int) -> Void)?
    var onBlocksAtRisk: (([String]) -> Void)?
    var onFootnotesChange: ((String) -> Void)?
    var onWebViewCreated: ((WKWebView) -> Void)?
    var onAIOperation: ((AIWritingOperation) -> Void)?
    var onTriggerGenerate: (() -> Void)?
    var onTriggerEvaluate: (() -> Void)?
    var onImagesPasted: (([PastedImage]) -> Void)?
    var onGalleryUpdateDropped: (() -> Void)?
    var onOutlineChanged: ((OutlineSnapshot) -> Void)?
    var onOutlineCurrent: ((Int) -> Void)?
    var onCodeViewChanged: ((Bool) -> Void)?
    var onHistoryChanged: ((_ undo: Bool, _ redo: Bool) -> Void)?
    var outlineOpen: Bool
    var aiEnabled: Bool
    var siteURL: String
    var hasTextSelection: Bool

    public init(
        handle: EditorHandle? = nil,
        html: Binding<String>,
        footnotes: String = "",
        baselineHTML: String = "",
        baselineFootnotes: String = "",
        bodyDirty: Bool = false,
        contentSyncPending: Binding<Bool> = .constant(false),
        onContentChange: @escaping (String) -> Void,
        onEditorReady: (() -> Void)? = nil,
        onInsertImage: (() -> Void)? = nil,
        onInsertGallery: ((GalleryEdit?) -> Void)? = nil,
        onCustomHTML: ((CustomHTMLRequest) -> Void)? = nil,
        onImageFilesDropped: (([URL]) -> Void)? = nil,
        onDropRejected: ((String) -> Void)? = nil,
        onSearchLinks: ((String) async throws -> [LinkSearchResult])? = nil,
        onRequestMediaSizes: ((Int) async -> WPMedia?)? = nil,
        onRequestSyncedPatterns: (([Int]) async -> [Int: SyncedPatternResult])? = nil,
        onOpenSyncedPattern: ((Int) -> Void)? = nil,
        onSelectionChanged: ((CGRect?) -> Void)? = nil,
        onStatsChanged: ((Int, Int) -> Void)? = nil,
        onBlocksAtRisk: (([String]) -> Void)? = nil,
        onFootnotesChange: ((String) -> Void)? = nil,
        onWebViewCreated: ((WKWebView) -> Void)? = nil,
        onAIOperation: ((AIWritingOperation) -> Void)? = nil,
        onTriggerGenerate: (() -> Void)? = nil,
        onTriggerEvaluate: (() -> Void)? = nil,
        onImagesPasted: (([PastedImage]) -> Void)? = nil,
        onGalleryUpdateDropped: (() -> Void)? = nil,
        onOutlineChanged: ((OutlineSnapshot) -> Void)? = nil,
        onOutlineCurrent: ((Int) -> Void)? = nil,
        onCodeViewChanged: ((Bool) -> Void)? = nil,
        onHistoryChanged: ((_ undo: Bool, _ redo: Bool) -> Void)? = nil,
        outlineOpen: Bool = false,
        aiEnabled: Bool = false,
        siteURL: String = "",
        hasTextSelection: Bool = false
    ) {
        self.handle = handle
        self._html = html
        self.footnotes = footnotes
        self.baselineHTML = baselineHTML
        self.baselineFootnotes = baselineFootnotes
        self.bodyDirty = bodyDirty
        self._contentSyncPending = contentSyncPending
        self.onContentChange = onContentChange
        self.onEditorReady = onEditorReady
        self.onInsertImage = onInsertImage
        self.onInsertGallery = onInsertGallery
        self.onCustomHTML = onCustomHTML
        self.onImageFilesDropped = onImageFilesDropped
        self.onDropRejected = onDropRejected
        self.onSearchLinks = onSearchLinks
        self.onRequestMediaSizes = onRequestMediaSizes
        self.onRequestSyncedPatterns = onRequestSyncedPatterns
        self.onOpenSyncedPattern = onOpenSyncedPattern
        self.onSelectionChanged = onSelectionChanged
        self.onStatsChanged = onStatsChanged
        self.onBlocksAtRisk = onBlocksAtRisk
        self.onFootnotesChange = onFootnotesChange
        self.onWebViewCreated = onWebViewCreated
        self.onAIOperation = onAIOperation
        self.onTriggerGenerate = onTriggerGenerate
        self.onTriggerEvaluate = onTriggerEvaluate
        self.onImagesPasted = onImagesPasted
        self.onGalleryUpdateDropped = onGalleryUpdateDropped
        self.onOutlineChanged = onOutlineChanged
        self.onOutlineCurrent = onOutlineCurrent
        self.onCodeViewChanged = onCodeViewChanged
        self.onHistoryChanged = onHistoryChanged
        self.outlineOpen = outlineOpen
        self.aiEnabled = aiEnabled
        self.siteURL = siteURL
        self.hasTextSelection = hasTextSelection
    }

    public func makeCoordinator() -> EditorCoordinator {
        let ready = onEditorReady
        return EditorCoordinator(onContentChange: onContentChange, onReady: { ready?() })
    }

    public func makeNSView(context: Context) -> EditorContainerView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "contentChanged")
        config.userContentController.add(context.coordinator, name: "editorReady")
        config.userContentController.add(context.coordinator, name: "insertImage")
        config.userContentController.add(context.coordinator, name: "insertGallery")
        config.userContentController.add(context.coordinator, name: "customHTML")
        config.userContentController.add(context.coordinator, name: "showLinkPicker")
        config.userContentController.add(context.coordinator, name: "requestMediaSizes")
        config.userContentController.add(context.coordinator, name: "requestSyncedPatterns")
        config.userContentController.add(context.coordinator, name: "openSyncedPattern")
        config.userContentController.add(context.coordinator, name: "selectionChanged")
        config.userContentController.add(context.coordinator, name: "statsChanged")
        config.userContentController.add(context.coordinator, name: "outlineChanged")
        config.userContentController.add(context.coordinator, name: "outlineCurrent")
        config.userContentController.add(context.coordinator, name: "codeViewChanged")
        config.userContentController.add(context.coordinator, name: "historyChanged")
        config.userContentController.add(context.coordinator, name: "blocksAtRisk")
        config.userContentController.add(context.coordinator, name: "footnotesChanged")
        config.userContentController.add(context.coordinator, name: "checkSpelling")
        config.userContentController.add(context.coordinator, name: "triggerGenerate")
        config.userContentController.add(context.coordinator, name: "triggerEvaluate")
        config.userContentController.add(context.coordinator, name: "openLink")
        config.userContentController.add(context.coordinator, name: "uploadPastedImages")

        let webView = DroppableWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.onImageFilesDropped = onImageFilesDropped
        webView.onDropRejected = onDropRejected
        webView.onAIOperation = onAIOperation
        webView.aiEnabled = aiEnabled
        webView.hasTextSelection = hasTextSelection
        context.coordinator.webView = webView
        handle?.coordinator = context.coordinator
        context.coordinator.handle = handle
        let onCreate = onWebViewCreated
        Task { @MainActor in onCreate?(webView) }
        context.coordinator.onInsertImage = onInsertImage
        context.coordinator.onInsertGallery = onInsertGallery
        context.coordinator.onCustomHTML = onCustomHTML
        context.coordinator.onSearchLinks = onSearchLinks
        context.coordinator.onRequestMediaSizes = onRequestMediaSizes
        context.coordinator.onRequestSyncedPatterns = onRequestSyncedPatterns
        context.coordinator.onOpenSyncedPattern = onOpenSyncedPattern
        context.coordinator.onSelectionChanged = onSelectionChanged
        context.coordinator.onStatsChanged = onStatsChanged
        context.coordinator.onBlocksAtRisk = onBlocksAtRisk
        context.coordinator.onFootnotesChange = onFootnotesChange
        context.coordinator.onTriggerGenerate = onTriggerGenerate
        context.coordinator.onTriggerEvaluate = onTriggerEvaluate
        context.coordinator.onImagesPasted = onImagesPasted
        context.coordinator.onGalleryUpdateDropped = onGalleryUpdateDropped
        context.coordinator.onOutlineChanged = onOutlineChanged
        context.coordinator.onOutlineCurrent = onOutlineCurrent
        context.coordinator.onCodeViewChanged = onCodeViewChanged
        context.coordinator.onHistoryChanged = onHistoryChanged
        context.coordinator.outlineOpen = outlineOpen
        loadEditorHTML(in: webView)
        return EditorContainerView(webView)
    }

    public func updateNSView(_ container: EditorContainerView, context: Context) {
        guard let nsView = container.webView else { return }
        let ready = onEditorReady
        context.coordinator.onContentChange = onContentChange
        context.coordinator.onReady = { ready?() }
        if contentSyncPending {
            context.coordinator.syncAfterNextSetContent = true
            DispatchQueue.main.async { contentSyncPending = false }
        }
        context.coordinator.setContent(html, footnotes: footnotes)
        context.coordinator.setChangeBaseline(baselineHTML, footnotes: baselineFootnotes)
        context.coordinator.setBodyDirty(bodyDirty)
        context.coordinator.onInsertImage = onInsertImage
        context.coordinator.onInsertGallery = onInsertGallery
        context.coordinator.onCustomHTML = onCustomHTML
        context.coordinator.onSearchLinks = onSearchLinks
        context.coordinator.onRequestMediaSizes = onRequestMediaSizes
        context.coordinator.onRequestSyncedPatterns = onRequestSyncedPatterns
        context.coordinator.onOpenSyncedPattern = onOpenSyncedPattern
        context.coordinator.onSelectionChanged = onSelectionChanged
        context.coordinator.onStatsChanged = onStatsChanged
        context.coordinator.onBlocksAtRisk = onBlocksAtRisk
        context.coordinator.onFootnotesChange = onFootnotesChange
        context.coordinator.onTriggerGenerate = onTriggerGenerate
        context.coordinator.onTriggerEvaluate = onTriggerEvaluate
        context.coordinator.onImagesPasted = onImagesPasted
        context.coordinator.onGalleryUpdateDropped = onGalleryUpdateDropped
        context.coordinator.onOutlineChanged = onOutlineChanged
        context.coordinator.onOutlineCurrent = onOutlineCurrent
        context.coordinator.onCodeViewChanged = onCodeViewChanged
        context.coordinator.onHistoryChanged = onHistoryChanged
        // Only kept in sync here: PostEditorView sends setOutlineActive itself, because it must
        // re-send it when a post finishes loading even though the pane was already open.
        context.coordinator.outlineOpen = outlineOpen
        if context.coordinator.aiEnabled != aiEnabled {
            context.coordinator.aiEnabled = aiEnabled
            nsView.evaluateJavaScript("window.setAIEnabled?.(\(aiEnabled))", completionHandler: nil)
        }
        if context.coordinator.siteURL != siteURL {
            context.coordinator.siteURL = siteURL
            nsView.evaluateJavaScript(EditorCoordinator.siteURLScript(siteURL), completionHandler: nil)
        }
        nsView.onImageFilesDropped = onImageFilesDropped
        nsView.onDropRejected = onDropRejected
        nsView.onAIOperation = onAIOperation
        nsView.aiEnabled = aiEnabled
        nsView.hasTextSelection = hasTextSelection
    }

    public static func dismantleNSView(_ container: EditorContainerView, coordinator: EditorCoordinator) {
        guard let webView = container.webView else { return }
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
        webView.onImageFilesDropped = nil
        webView.onDropRejected = nil
        webView.onAIOperation = nil
        coordinator.handle?.dismantled = (webView, coordinator)
        webView.removeFromSuperview()
    }

    private func loadEditorHTML(in webView: WKWebView) {
        guard let htmlURL = Bundle.main.url(forResource: "editor", withExtension: "html") else { return }
        // loadFileURL with allowingReadAccessTo grants the page access to the whole Resources
        // directory, so the relative ./tiptap-bundle.js import resolves to the bundled file.
        // All imports are same-origin (file://), so no cross-origin restrictions apply.
        webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
    }
}
