// Captures the live demo's window at 2 pixels per point in WebKit, in Light or Dark, after a script has
// staged it: the demo side of a fidelity comparison (capture.md, "The live demo"). The window alone, as
// Quill's references are: the 1040×680 #window, without the page's shadow margin.
//
//   swiftc -O video/fidelity/demo-capture.swift -o video/out/demo-capture
//   video/out/demo-capture <url> <out.png> light|dark [script]
//
// <url> is the demo page served by the `site` launch entry (http://localhost:8771/demo/window.html). The
// script is the body of an async function run in the page once the demo has drawn its first state; it
// reads the demo's own globals (state, editorWin, toggleInspector, showTab…).

import AppKit
import WebKit

@MainActor
final class Capture: NSObject, WKNavigationDelegate {
    let webView: WKWebView
    let window: NSWindow
    var loaded: CheckedContinuation<Void, Error>?

    init(dark: Bool) {
        // The page: the 1040×680 window plus a 48-point margin on every side.
        let frame = NSRect(x: 0, y: 0, width: 1136, height: 776)
        webView = WKWebView(frame: frame, configuration: WKWebViewConfiguration())
        webView.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        webView.setValue(false, forKey: "drawsBackground")
        webView.underPageBackgroundColor = .clear
        window = NSWindow(contentRect: frame.offsetBy(dx: -30000, dy: -30000), styleMask: .borderless, backing: .buffered, defer: false)
        super.init()
        webView.navigationDelegate = self
        window.contentView = webView
        window.orderFrontRegardless()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded?.resume()
        loaded = nil
    }

    // A page that never loads (the site server isn't running) fails here, so the command exits with the error.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loaded?.resume(throwing: error)
        loaded = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loaded?.resume(throwing: error)
        loaded = nil
    }

    func run(url: URL, out: URL, script: String) async throws {
        try await withCheckedThrowingContinuation { cont in
            loaded = cont
            webView.load(URLRequest(url: url))
        }
        // Ready once the demo has its state and the editor has drawn (fonts, images, two frames).
        _ = try await webView.callAsyncJavaScript("""
            for (let i = 0; i < 300 && !(typeof state !== 'undefined' && state && editorWin); i++) await new Promise(r => setTimeout(r, 50))
            await document.fonts.ready
            await new Promise(r => setTimeout(r, 1000))
            return true
            """, contentWorld: .page)
        if !script.isEmpty {
            _ = try await webView.callAsyncJavaScript(script + "\nreturn true", contentWorld: .page)
        }
        _ = try await webView.callAsyncJavaScript("await new Promise(r => setTimeout(r, 600)); return true", contentWorld: .page)

        let config = WKSnapshotConfiguration()
        config.rect = NSRect(x: 48, y: 48, width: 1040, height: 680)
        config.afterScreenUpdates = true
        config.snapshotWidth = NSNumber(value: 2080 / window.backingScaleFactor)
        let image = try await webView.takeSnapshot(configuration: config)
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            throw URLError(.cannotDecodeContentData)
        }
        try png.write(to: out)
        print("\(out.path) \(cg.width)×\(cg.height)")
    }
}

let args = CommandLine.arguments
guard args.count >= 4, let url = URL(string: args[1]), ["light", "dark"].contains(args[3]) else {
    FileHandle.standardError.write("usage: demo-capture <url> <out.png> light|dark [script]\n".data(using: .utf8)!)
    exit(2)
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
Task { @MainActor in
    do {
        let capture = Capture(dark: args[3] == "dark")
        try await capture.run(url: url, out: URL(fileURLWithPath: args[2]), script: args.count > 4 ? args[4] : "")
        exit(0)
    } catch {
        FileHandle.standardError.write("demo-capture: \(error)\n".data(using: .utf8)!)
        exit(1)
    }
}
app.run()
