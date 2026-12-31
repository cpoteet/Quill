import Foundation
import Testing
import WebKit
@testable import QuillKit

@Suite struct EditorCoordinatorTests {

    // MARK: - isEditorPage

    @Test func onlyTheEditorsOwnFileMayLoad() {
        let editor = URL(fileURLWithPath: "/App/Quill.app/Contents/Resources/editor.html")
        #expect(EditorCoordinator.isEditorPage(editor, editorURL: editor))
        #expect(EditorCoordinator.isEditorPage(URL(string: "file:///App/Quill.app/Contents/Resources/editor.html#top")!, editorURL: editor))
        #expect(!EditorCoordinator.isEditorPage(URL(fileURLWithPath: "/App/Quill.app/Contents/Resources/tiptap-bundle.js"), editorURL: editor))
        #expect(!EditorCoordinator.isEditorPage(URL(fileURLWithPath: "/Users/me/Documents/notes.html"), editorURL: editor))
        #expect(!EditorCoordinator.isEditorPage(URL(fileURLWithPath: "/App/Quill.app/Contents/Resources/../../../../etc/passwd"), editorURL: editor))
        #expect(!EditorCoordinator.isEditorPage(URL(string: "https://example.com/editor.html")!, editorURL: editor))
    }

    // MARK: - isAllowedExternalURL (S2)

    @Test func httpURLIsAllowed() {
        let url = URL(string: "http://example.com/post")!
        #expect(EditorCoordinator.isAllowedExternalURL(url))
    }

    @Test func httpsURLIsAllowed() {
        let url = URL(string: "https://example.com/post")!
        #expect(EditorCoordinator.isAllowedExternalURL(url))
    }

    @Test func mailtoURLIsAllowed() {
        let url = URL(string: "mailto:user@example.com")!
        #expect(EditorCoordinator.isAllowedExternalURL(url))
    }

    @Test func fileURLIsNotAllowed() {
        let url = URL(string: "file:///etc/passwd")!
        #expect(!EditorCoordinator.isAllowedExternalURL(url))
    }

    @Test func javascriptURLIsNotAllowed() {
        let url = URL(string: "javascript:alert(1)")!
        #expect(!EditorCoordinator.isAllowedExternalURL(url))
    }

    @Test func ftpURLIsNotAllowed() {
        let url = URL(string: "ftp://example.com/file")!
        #expect(!EditorCoordinator.isAllowedExternalURL(url))
    }

    @Test func schemeCheckIsCaseInsensitive() {
        let url = URL(string: "HTTPS://example.com/post")!
        #expect(EditorCoordinator.isAllowedExternalURL(url))
    }

    // MARK: - mediaSizesDict(for:)

    private func decodeMedia(_ json: String) throws -> WPMedia {
        try JSONDecoder().decode(WPMedia.self, from: json.data(using: .utf8)!)
    }

    @Test func mediaSizesDictAddsFullFallbackWhenSizesOmitsIt() throws {
        // WordPress commonly omits "full" from media_details.sizes even though it lists others.
        let json = """
        {"id":1,"source_url":"https://example.com/full.jpg",
         "media_details":{"width":2000,"height":1000,
           "sizes":{"medium":{"source_url":"https://example.com/medium.jpg","width":300,"height":150}}}}
        """
        let media = try decodeMedia(json)
        let dict = try #require(EditorCoordinator.mediaSizesDict(for: media))
        let full = try #require(dict["full"])
        #expect(full["url"] as? String == "https://example.com/full.jpg")
        #expect(full["width"] as? Int == 2000)
        #expect(full["height"] as? Int == 1000)
        // The pre-existing "medium" entry is left untouched.
        let medium = try #require(dict["medium"])
        #expect(medium["url"] as? String == "https://example.com/medium.jpg")
    }

    @Test func mediaSizesDictPreservesExistingFullEntry() throws {
        let json = """
        {"id":1,"source_url":"https://example.com/full.jpg",
         "media_details":{"sizes":{"full":{"source_url":"https://example.com/actual-full.jpg","width":4000,"height":2000}}}}
        """
        let media = try decodeMedia(json)
        let dict = try #require(EditorCoordinator.mediaSizesDict(for: media))
        // Does not overwrite a "full" entry the server already provided.
        #expect(dict["full"]?["url"] as? String == "https://example.com/actual-full.jpg")
    }

    @Test func mediaSizesDictFallsBackToSourceURLWhenNoSizesAtAll() throws {
        let json = """
        {"id":1,"source_url":"https://example.com/only.jpg"}
        """
        let media = try decodeMedia(json)
        let dict = try #require(EditorCoordinator.mediaSizesDict(for: media))
        #expect(dict.count == 1)
        #expect(dict["full"]?["url"] as? String == "https://example.com/only.jpg")
    }

    @Test func mediaSizesDictReturnsNilWhenSourceURLIsEmpty() throws {
        let json = """
        {"id":1}
        """
        let media = try decodeMedia(json)
        #expect(EditorCoordinator.mediaSizesDict(for: media) == nil)
    }

    // MARK: - Message handler names

    /// Every `window.webkit.messageHandlers.<name>` the editor posts to is registered by
    /// `EditorView` and handled by `EditorCoordinator`. The jsdom suites stub every handler, so a
    /// page posting to a name Swift never registered (`outlineChanged`, say) passes all of them
    /// while the message goes nowhere in the app.
    @Test func everyHandlerThePagePostsToIsRegisteredAndHandled() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        // Commented-out lines don't count: a disabled registration must fail the test.
        let source = { (path: String) in
            try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
                .split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
        }
        let names = { (pattern: String, text: String) -> Set<String> in
            let regex = try! NSRegularExpression(pattern: pattern)
            return Set(regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map {
                String(text[Range($0.range(at: 1), in: text)!])
            })
        }
        let resources = root.appendingPathComponent("Sources/QuillKit/Resources")
        let pageFiles = try FileManager.default.contentsOfDirectory(atPath: resources.path)
            .filter { ($0.hasSuffix(".js") || $0.hasSuffix(".html")) && $0 != "tiptap-bundle.js" }
        var posted = Set<String>()
        for file in pageFiles {
            posted.formUnion(names(#"messageHandlers\??\.(\w+)"#, try source("Sources/QuillKit/Resources/\(file)")))
        }
        let registered = names(#"userContentController\.add\(context\.coordinator, name: "(\w+)"\)"#,
                               try source("Sources/QuillKit/Views/Editor/EditorView.swift"))
        let handled = names(#"^\s+case "(\w+)":"#.replacingOccurrences(of: "^", with: "(?m)^"),
                            try source("Sources/QuillKit/Views/Editor/EditorCoordinator.swift"))
        #expect(posted.isSuperset(of: ["outlineChanged", "outlineCurrent", "contentChanged"]), "the scan found the page's handlers")
        #expect(posted.subtracting(registered).isEmpty, "posted but never registered: \(posted.subtracting(registered).sorted())")
        #expect(registered.subtracting(handled).isEmpty, "registered but not handled: \(registered.subtracting(handled).sorted())")
    }
}

@Suite("setContent push decision")
struct EditorPushDecisionTests {
    @Test("identical content and footnotes is skipped")
    func skipsIdentical() {
        var state = EditorPushState()
        #expect(state.shouldPush(html: "<p>A</p>", footnotes: "[]"))
        state.record(html: "<p>A</p>", footnotes: "[]")
        #expect(!state.shouldPush(html: "<p>A</p>", footnotes: "[]"))
    }

    @Test("a footnote-only difference still pushes")
    func pushesOnFootnoteChange() {
        var state = EditorPushState()
        state.record(html: "<p>A</p>", footnotes: "[]")
        #expect(state.shouldPush(html: "<p>A</p>", footnotes: #"[{"content":"note"}]"#))
    }

    @Test("nil and empty footnotes are the same absence")
    func nilMatchesEmpty() {
        var state = EditorPushState()
        state.record(html: "<p>A</p>", footnotes: nil)
        #expect(!state.shouldPush(html: "<p>A</p>", footnotes: ""))
    }

    @Test("a content difference pushes whatever the footnotes say")
    func pushesOnContentChange() {
        var state = EditorPushState()
        state.record(html: "<p>A</p>", footnotes: "[]")
        #expect(state.shouldPush(html: "<p>B</p>", footnotes: "[]"))
    }

    // contentChanged only knows the HTML. If it reset the footnotes half, the very
    // next updateNSView would re-push identical content and wipe the user's caret.
    @Test("recording the HTML alone leaves the recorded footnotes intact")
    func recordHTMLKeepsFootnotes() {
        var state = EditorPushState()
        state.record(html: "<p>A</p>", footnotes: #"[{"id":"fn-a"}]"#)
        state.recordHTML("<p>A edited</p>")
        #expect(!state.shouldPush(html: "<p>A edited</p>", footnotes: #"[{"id":"fn-a"}]"#))
        #expect(state.shouldPush(html: "<p>A edited</p>", footnotes: "[]"))
    }

    // The mirror image: footnotesChanged only knows the notes.
    @Test("recording the footnotes alone leaves the recorded HTML intact")
    func recordFootnotesKeepsHTML() {
        var state = EditorPushState()
        state.record(html: "<p>A</p>", footnotes: "[]")
        state.recordFootnotes(#"[{"id":"fn-a"}]"#)
        #expect(!state.shouldPush(html: "<p>A</p>", footnotes: #"[{"id":"fn-a"}]"#))
        #expect(state.shouldPush(html: "<p>B</p>", footnotes: #"[{"id":"fn-a"}]"#))
    }

    // Two posts sharing a body and differing only in their notes: the whole reason
    // the dedupe key is a pair. Switching A → B → A must push all three times.
    @Test("switching between two posts with the same body still pushes each time")
    func pushesForEachPostSharingABody() {
        let body = "<p>Shared</p>"
        var state = EditorPushState()
        #expect(state.shouldPush(html: body, footnotes: #"[{"id":"a"}]"#))
        state.record(html: body, footnotes: #"[{"id":"a"}]"#)
        #expect(state.shouldPush(html: body, footnotes: #"[{"id":"b"}]"#))
        state.record(html: body, footnotes: #"[{"id":"b"}]"#)
        #expect(state.shouldPush(html: body, footnotes: #"[{"id":"a"}]"#))
    }

    // A fresh state matches an editor that has not loaded anything, so an empty
    // post is legitimately skipped — but only the first time.
    @Test("an empty post is skipped on a fresh state and pushed after any load")
    func emptyPostAfterARealOne() {
        var state = EditorPushState()
        #expect(!state.shouldPush(html: "", footnotes: ""))
        state.record(html: "<p>A</p>", footnotes: "[]")
        #expect(state.shouldPush(html: "", footnotes: ""))
    }

    // MARK: - Change bar baseline

    @Test func changeBaselineJSEscapesQuotesAndNewlines() throws {
        let js = try #require(EditorCoordinator.changeBaselineJS(html: "<p>\"a\"\n</p>", footnotes: "[]"))
        #expect(js.hasPrefix("window.setChangeBaseline?.("))
        #expect(js.contains(#"\"a\"\n"#))
    }

    @Test func changeBaselineJSPassesFootnotesThrough() throws {
        let footnotes = #"[{"id":"x"}]"#
        let js = try #require(EditorCoordinator.changeBaselineJS(html: "<p>A</p>", footnotes: footnotes))
        let args = String(js.dropFirst("window.setChangeBaseline?.(".count).dropLast())
        let decoded = try JSONDecoder().decode([String].self, from: Data("[\(args)]".utf8))
        #expect(decoded == ["<p>A</p>", footnotes])
    }

    // A new empty local draft has "" as its baseline, and must still get one.
    @Test func firstEmptyBaselineIsSent() {
        var state = BaselinePushState()
        #expect(state.shouldPush(html: "", footnotes: ""))
        state.record(html: "", footnotes: "")
        #expect(!state.shouldPush(html: "", footnotes: ""))
        state.record(html: "<p>A</p>", footnotes: "[]")
        #expect(state.shouldPush(html: "", footnotes: ""))
    }

    // MARK: - Spell checking

    @MainActor @Test func aClosedEditorsWebViewLivesUntilItsFlushAndNoLonger() {
        let handle = EditorHandle()
        weak var webView: DroppableWebView?
        var container: EditorContainerView?
        autoreleasepool {
            let view = DroppableWebView(frame: .zero, configuration: WKWebViewConfiguration())
            webView = view
            view.onImageFilesDropped = { [view] _ in _ = view }
            view.onDropRejected = { [view] _ in _ = view }
            view.onAIOperation = { [view] _ in _ = view }
            let coordinator = EditorCoordinator(onContentChange: { _ in }, onReady: {})
            coordinator.handle = handle
            container = EditorContainerView(view)
            EditorView.dismantleNSView(container!, coordinator: coordinator)
        }
        #expect(webView != nil && handle.dismantled != nil)
        #expect(container?.subviews.isEmpty == true)
        autoreleasepool { handle.releaseDismantled() }
        #expect(webView == nil, "the container, which SwiftUI may keep, must not keep the web view")
    }

    @MainActor @Test func misspelledWordsReturnsOnMainActorWithoutTrapping() async {
        let words = await withCheckedContinuation { continuation in
            EditorCoordinator.misspelledWords(in: "This sentance has a speling mistake.") {
                continuation.resume(returning: $0)
            }
        }
        #expect(words.contains("speling"))
        #expect(words.contains("sentance"))
    }

    // MARK: - Pasted images

    @Test("a base64 image data URL decodes to its bytes, type and token")
    func pastedImageDecodesDataURL() {
        let image = PastedImage.decode(["token": "paste-1", "dataURL": "data:image/png;base64,iVBORw0K"])
        #expect(image?.token == "paste-1")
        #expect(image?.mimeType == "image/png")
        #expect(image?.data == Data(base64Encoded: "iVBORw0K"))
    }

    @Test("a screenshot paste has no token, so it goes in at the cursor")
    func pastedImageWithoutToken() {
        #expect(PastedImage.decode(["token": NSNull(), "dataURL": "data:image/jpeg;base64,/9j/"])?.token == nil)
    }

    @Test("anything that is not a base64 image data URL is refused")
    func pastedImageRefusesOtherURLs() {
        #expect(PastedImage.decode(["dataURL": "data:text/html;base64,PGI+"]) == nil)
        #expect(PastedImage.decode(["dataURL": "data:image/png,rawbytes"]) == nil)
        #expect(PastedImage.decode(["dataURL": "https://example.com/a.png"]) == nil)
        #expect(PastedImage.decode([:]) == nil)
    }

    @Test("every token Swift is done with is released, JSON-encoded, and none means no call")
    func pastedImageForgetScript() {
        #expect(PastedImage.forgetScript([]) == nil)
        #expect(PastedImage.forgetScript(["paste-1", "a\"b"]) == #"["paste-1","a\"b"].forEach(t => window.forgetPastedImage?.(t))"#)
    }
}

// MARK: - Content bridge

@MainActor private final class ScriptedWebView: WKWebView {
    var scripts: [String] = []
    var replies: [String: Any] = [:]
    var held: [(Any?, (any Error)?) -> Void] = []
    var holdSetContent = false

    override func evaluateJavaScript(_ javaScriptString: String, completionHandler: (@MainActor @Sendable (Any?, (any Error)?) -> Void)? = nil) {
        scripts.append(javaScriptString)
        guard let completionHandler else { return }
        if holdSetContent, javaScriptString.hasPrefix("setContent(") {
            held.append(completionHandler)
            return
        }
        let reply = replies.first { javaScriptString.hasPrefix($0.key) }?.value
        completionHandler(reply, nil)
    }
}

@MainActor private final class Message: WKScriptMessage {
    private let messageName: String
    private let messageBody: Any
    init(_ name: String, _ body: Any) {
        messageName = name
        messageBody = body
        super.init()
    }
    override var name: String { messageName }
    override var body: Any { messageBody }
}

private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) { self.value = value }
}

@MainActor @Suite struct EditorCoordinatorBridgeTests {
    private let webView = ScriptedWebView()
    private let coordinator: EditorCoordinator
    private let log = Log()

    private final class Log {
        var html: [String] = []
        var footnotes: [String] = []
    }

    init() {
        let log = self.log
        coordinator = EditorCoordinator(onContentChange: { log.html.append($0) }, onReady: {})
        coordinator.onFootnotesChange = { log.footnotes.append($0) }
        coordinator.webView = webView
        coordinator.isReady = true
    }

    private func deliver(_ name: String, _ body: Any) {
        coordinator.userContentController(WKUserContentController(), didReceive: Message(name, body))
    }

    private func drainMainQueue() async {
        await withCheckedContinuation { continuation in DispatchQueue.main.async { continuation.resume() } }
    }

    @Test func setContentCarriesTheSyncFlagOnlyForTheNextPush() {
        coordinator.setContent("<p>A</p>", footnotes: "[]")
        coordinator.syncAfterNextSetContent = true
        coordinator.setContent("<p>B</p>", footnotes: "[]")
        coordinator.setContent("<p>C</p>", footnotes: "[]")
        let pushes = webView.scripts.filter { $0.hasPrefix("setContent(") }
        #expect(pushes.map { $0.hasSuffix(", false)") } == [true, false, true])
        #expect(pushes[1].hasSuffix(", true)"))
        #expect(webView.scripts.filter { $0 == "window.syncContentToSwift?.()" }.count == 1)
    }

    @Test func aRepeatedBaselineOrDirtyFlagIsSentOnce() {
        coordinator.setChangeBaseline("<p>A</p>", footnotes: "[]")
        coordinator.setChangeBaseline("<p>A</p>", footnotes: "[]")
        coordinator.setBodyDirty(true)
        coordinator.setBodyDirty(true)
        coordinator.setBodyDirty(false)
        #expect(webView.scripts.filter { $0.hasPrefix("window.setChangeBaseline") }.count == 1)
        #expect(webView.scripts.filter { $0.hasPrefix("window.setBodyDirty") } == ["window.setBodyDirty?.(true)", "window.setBodyDirty?.(false)"])
    }

    // The editor drops its baseline on every load, so an unchanged one (Revert) must go again.
    @Test func newContentResendsAnUnchangedBaseline() {
        coordinator.setContent("<p>A2</p>", footnotes: "[]")
        coordinator.setChangeBaseline("<p>A</p>", footnotes: "[]")
        coordinator.setContent("<p>A</p>", footnotes: "[]")
        coordinator.setChangeBaseline("<p>A</p>", footnotes: "[]")
        #expect(webView.scripts.filter { $0.hasPrefix("window.setChangeBaseline") }.count == 2)
    }

    @Test func theBaselineWaitsForReadyAndFollowsTheContent() async {
        coordinator.isReady = false
        coordinator.setContent("<p>A2</p>", footnotes: "[]")
        coordinator.setChangeBaseline("<p>A</p>", footnotes: "[]")
        coordinator.setBodyDirty(true)
        #expect(webView.scripts.isEmpty)
        deliver("editorReady", "")
        await drainMainQueue()
        let order = webView.scripts.map { String($0.prefix(while: { $0 != "(" && $0 != "?" })) }
        #expect(order == ["setContent", "window.setChangeBaseline", "window.setBodyDirty"])
    }

    // MARK: Outline pane

    private static let outlineBody: [String: Any] = [
        "rev": 4,
        "snapshot": [
            "movableCount": 4,
            "blocks": [["index": 0, "marker": ["kind": "text", "value": "h2", "label": "Heading 2"], "text": "A", "level": 2, "sectionEnd": 2]],
        ] as [String: Any],
        "moved": ["from": 2, "to": 4, "newFrom": 0],
    ]

    @Test func outlineChangedMessageReachesTheCallback() async {
        let received = Box<[OutlineSnapshot]>([])
        coordinator.onOutlineChanged = { received.value.append($0) }
        deliver("outlineChanged", Self.outlineBody)
        await drainMainQueue()
        #expect(received.value.count == 1)
        #expect(received.value.first?.rev == 4)
        #expect(received.value.first?.moved == OutlineMove(from: 2, to: 4, newFrom: 0))
        #expect(received.value.first?.blocks.map(\.text) == ["A"])
    }

    @Test func malformedOutlineMessageIsIgnored() async {
        let received = Box<[OutlineSnapshot]>([])
        coordinator.onOutlineChanged = { received.value.append($0) }
        deliver("outlineChanged", ["rev": "four"])
        deliver("outlineChanged", "nonsense")
        await drainMainQueue()
        #expect(received.value.isEmpty)
    }

    @Test func outlineCurrentMessageReachesTheCallback() async {
        let received = Box<[Int]>([])
        coordinator.onOutlineCurrent = { received.value.append($0) }
        deliver("outlineCurrent", 5)
        deliver("outlineCurrent", -1)
        deliver("outlineCurrent", "five")
        await drainMainQueue()
        #expect(received.value == [5, -1])
    }

    @Test func historyChangedMessageReachesTheCallback() async {
        // The Outline list's Edit → Undo / Redo are enabled from this.
        let received = Box<[[Bool]]>([])
        coordinator.onHistoryChanged = { received.value.append([$0, $1]) }
        deliver("historyChanged", ["undo": true, "redo": false])
        deliver("historyChanged", ["undo": false, "redo": true])
        deliver("historyChanged", ["undo": "yes"])
        deliver("historyChanged", "nonsense")
        await drainMainQueue()
        #expect(received.value == [[true, false], [false, true]])
    }

    @Test func codeViewMessageReachesTheCallback() async {
        // View → Show/Hide Code View names itself from this.
        let received = Box<[Bool]>([])
        coordinator.onCodeViewChanged = { received.value.append($0) }
        deliver("codeViewChanged", true)
        deliver("codeViewChanged", false)
        deliver("codeViewChanged", "true")
        await drainMainQueue()
        #expect(received.value == [true, false])
    }

    @Test func editorReadyReopensTheOutlineFeedAfterTheContent() async {
        coordinator.isReady = false
        coordinator.outlineOpen = true
        coordinator.setContent("<p>A</p>", footnotes: "[]")
        deliver("editorReady", "")
        await drainMainQueue()
        #expect(webView.scripts.first?.hasPrefix("setContent(") == true)
        #expect(webView.scripts.last == "window.setOutlineActive?.(true)")
    }

    @Test func editorReadySendsNoOutlineCallWhileThePaneIsClosed() async {
        coordinator.isReady = false
        deliver("editorReady", "")
        await drainMainQueue()
        #expect(!webView.scripts.contains { $0.contains("setOutlineActive") })
    }

    @Test func outlineScriptOpensOrClosesTheFeed() {
        #expect(EditorCoordinator.outlineActiveScript(true) == "window.setOutlineActive?.(true)")
        #expect(EditorCoordinator.outlineActiveScript(false) == "window.setOutlineActive?.(false)")
    }

    @Test func flushHandsTheUnpostedTypingToSwiftAndRecordsIt() async {
        webView.replies["window.flushContent"] = ["html": "<p>typed</p>", "footnotes": #"[{"id":"fn-a"}]"#]
        await coordinator.flushPendingContent()
        #expect(log.html == ["<p>typed</p>"])
        #expect(log.footnotes == [#"[{"id":"fn-a"}]"#])
        let evaluated = webView.scripts.count
        coordinator.setContent("<p>typed</p>", footnotes: #"[{"id":"fn-a"}]"#)
        #expect(webView.scripts.count == evaluated, "the flushed content was pushed back into the editor")
    }

    @Test func insertImagePassesTheMediaWidthForAnInlineImage() {
        coordinator.insertImage(url: "https://x/a.png", mediaId: 42, alt: "Alt", width: 800)
        #expect(webView.scripts.last == #"insertImage("https:\/\/x\/a.png", 42, "Alt", 800)"#)
        coordinator.insertImage(url: "https://x/a.png", mediaId: 42, alt: nil, width: nil)
        #expect(webView.scripts.last == #"insertImage("https:\/\/x\/a.png", 42, null, null)"#)
    }

    @Test func insertImagePassesTheLibraryCaptionWhenThereIsOne() {
        coordinator.insertImage(url: "https://x/a.png", mediaId: 42, alt: nil, width: nil,
                                caption: #"By <a href="https://x">Jane</a>"#)
        #expect(webView.scripts.last == #"insertImage("https:\/\/x\/a.png", 42, null, null, "By <a href=\"https:\/\/x\">Jane<\/a>")"#)
        coordinator.insertImage(url: "https://x/a.png", mediaId: 42, alt: nil, width: nil, caption: "")
        #expect(webView.scripts.last == #"insertImage("https:\/\/x\/a.png", 42, null, null)"#)
    }

    private func waitForScripts(_ count: Int) async {
        for _ in 0..<200 where webView.scripts.count < count {
            await drainMainQueue()
            await Task.yield()
        }
    }

    @Test func aSyncedPatternRequestAnswersEachRefWithItsOwnGeneration() async {
        let asked = Box<[[Int]]>([])
        coordinator.onRequestSyncedPatterns = { refs in
            asked.value.append(refs)
            return [1: .loaded(WPSyncedPattern(id: 1, title: "One")), 2: .notFound]
        }
        deliver("requestSyncedPatterns", ["generation": 4, "refs": [1, 2]])
        await waitForScripts(2)
        #expect(webView.scripts.count == 2)
        #expect(webView.scripts.contains { $0.hasPrefix("setSyncedPattern(4, 1, ") && $0.contains("One") })
        #expect(webView.scripts.contains { $0.hasPrefix("setSyncedPattern(4, 2, ") && $0.contains("notFound") })
        #expect(asked.value == [[1, 2]], "the refs went out as one request")
    }

    @Test func aRefTheHandlerLeftOutIsAnsweredAsFailed() async {
        coordinator.onRequestSyncedPatterns = { _ in [:] }
        deliver("requestSyncedPatterns", ["generation": 4, "refs": [9]])
        await waitForScripts(1)
        #expect(webView.scripts.count == 1)
        #expect(webView.scripts.first?.hasPrefix("setSyncedPattern(4, 9, ") == true)
        #expect(webView.scripts.first?.contains(#""failed":true"#) == true)
    }

    @Test func aSyncedPatternRequestWithoutAHandlerSendsNothing() async {
        deliver("requestSyncedPatterns", ["generation": 4, "refs": [1]])
        await drainMainQueue()
        #expect(webView.scripts.isEmpty)
    }

    @Test func aMalformedSyncedPatternRequestIsIgnored() async {
        let asked = Box<[Int]>([])
        coordinator.onRequestSyncedPatterns = { refs in asked.value += refs; return [:] }
        deliver("requestSyncedPatterns", ["generation": 4])
        deliver("requestSyncedPatterns", ["refs": [1]])
        deliver("requestSyncedPatterns", ["generation": 4, "refs": ["1"]])
        deliver("requestSyncedPatterns", "nope")
        await drainMainQueue()
        await Task.yield()
        #expect(asked.value.isEmpty)
        #expect(webView.scripts.isEmpty)
    }

    @Test func openingASyncedPatternHandsTheRefToTheHandler() async {
        let opened = Box<[Int]>([])
        coordinator.onOpenSyncedPattern = { opened.value.append($0) }
        deliver("openSyncedPattern", ["ref": 123])
        deliver("openSyncedPattern", ["ref": "123"])
        deliver("openSyncedPattern", [:] as [String: Any])
        await drainMainQueue()
        #expect(opened.value == [123])
    }

    @Test func flushWithNothingPendingChangesNothing() async {
        webView.replies["window.flushContent"] = NSNull()
        await coordinator.flushPendingContent()
        #expect(log.html.isEmpty && log.footnotes.isEmpty)
    }

    @Test func flushBeforeTheEditorIsReadyAsksNothing() async {
        coordinator.isReady = false
        await coordinator.flushPendingContent()
        #expect(webView.scripts.isEmpty)
    }

    @Test func aContentMessageAlreadyReceivedLandsBeforeTheFlush() async {
        webView.replies["window.flushContent"] = ["html": "<p>newest</p>", "footnotes": "[]"]
        deliver("contentChanged", "<p>older</p>")
        await coordinator.flushPendingContent()
        #expect(log.html == ["<p>older</p>", "<p>newest</p>"])
    }

    @Test func messagesFromTheReplacedDocumentAreDroppedUntilSetContentAnswers() async {
        webView.holdSetContent = true
        coordinator.setContent("<p>next post</p>", footnotes: "[]")
        deliver("contentChanged", "<p>previous post</p>")
        deliver("footnotesChanged", #"[{"id":"old"}]"#)
        await drainMainQueue()
        #expect(log.html.isEmpty && log.footnotes.isEmpty)

        for reply in webView.held { reply(nil, nil) }
        deliver("contentChanged", "<p>next post, edited</p>")
        deliver("footnotesChanged", "[]")
        await drainMainQueue()
        #expect(log.html == ["<p>next post, edited</p>"])
        #expect(log.footnotes == ["[]"])
    }
}

@Suite struct SyncedPatternScriptTests {
    private func argument(_ script: String) throws -> [String: Any] {
        let prefix = "setSyncedPattern(7, 123, "
        #expect(script.hasPrefix(prefix))
        #expect(script.hasSuffix(")"))
        let json = String(script.dropFirst(prefix.count).dropLast())
        return try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    @Test func syncedPatternJSLoaded() throws {
        let pattern = WPSyncedPattern(id: 123, title: "Newsletter signup")
        let script = EditorCoordinator.syncedPatternJS(generation: 7, ref: 123, result: .loaded(pattern))
        #expect(script.contains("setSyncedPattern(7, 123,"))
        let arg = try argument(script)
        #expect(arg["title"] as? String == "Newsletter signup")
        #expect(arg.count == 1)
    }

    @Test func syncedPatternJSEscapesQuotesAndScriptClose() throws {
        let title = #"A "quoted" </script> title"#
        let pattern = WPSyncedPattern(id: 123, title: title)
        let arg = try argument(EditorCoordinator.syncedPatternJS(generation: 7, ref: 123, result: .loaded(pattern)))
        #expect(arg["title"] as? String == title)
    }

    @Test func syncedPatternJSNotFound() {
        #expect(EditorCoordinator.syncedPatternJS(generation: 7, ref: 123, result: .notFound).contains(#""notFound":true"#))
    }

    @Test func syncedPatternJSFailed() {
        #expect(EditorCoordinator.syncedPatternJS(generation: 7, ref: 123, result: .failed).contains(#""failed":true"#))
    }
}

// The connected site's address reaches the page as one JSON string literal, whatever it holds.
@Suite struct SiteURLScriptTests {
    private func argument(_ script: String) throws -> String {
        let prefix = "window.setSiteURL?.("
        #expect(script.hasPrefix(prefix))
        #expect(script.hasSuffix(")"))
        let literal = String(script.dropFirst(prefix.count).dropLast())
        return try JSONDecoder().decode(String.self, from: Data(literal.utf8))
    }

    @Test func aSiteURLIsPassedAsOneStringLiteral() throws {
        #expect(try argument(EditorCoordinator.siteURLScript("https://example.com/blog/")) == "https://example.com/blog/")
    }

    @Test func quotesBackslashesAndAClosingParenStayInsideTheLiteral() throws {
        let hostile = #"https://x.test/"); alert(1); ("\ "#
        let script = EditorCoordinator.siteURLScript(hostile)
        #expect(try argument(script) == hostile)
        #expect(!script.contains(#"/"); alert"#))
    }

    @Test func noSiteSendsTheEmptyString() throws {
        #expect(try argument(EditorCoordinator.siteURLScript("")) == "")
    }
}
