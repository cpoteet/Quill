import AppKit
import AVFoundation
import WebKit

final class FileSchemeHandler: NSObject, WKURLSchemeHandler {
    let root: URL
    init(root: URL) { self.root = root }

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let file = root.appendingPathComponent(url.path.removingPercentEncoding ?? url.path)
        guard file.standardizedFileURL.path.hasPrefix(root.path), let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let types = ["html": "text/html", "js": "text/javascript", "css": "text/css", "svg": "image/svg+xml", "woff2": "font/woff2", "png": "image/png", "webp": "image/webp", "json": "application/json"]
        let mime = types[file.pathExtension] ?? "application/octet-stream"
        task.didReceive(URLResponse(url: url, mimeType: mime, expectedContentLength: data.count, textEncodingName: mime.hasPrefix("text") ? "utf-8" : nil))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}

@MainActor
final class Renderer: NSObject, WKNavigationDelegate {
    let options: Options
    let webView: WKWebView
    let window: NSWindow
    var loaded: CheckedContinuation<Void, Never>?

    init(options: Options) {
        self.options = options
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(FileSchemeHandler(root: options.root), forURLScheme: "quill-video")
        let stageWidth = options.tour ? 3160 : width
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: stageWidth, height: height), configuration: config)
        webView.appearance = NSAppearance(named: .aqua)
        if options.tour || !options.stillSet.isEmpty {
            webView.setValue(false, forKey: "drawsBackground")
            webView.underPageBackgroundColor = .clear
        }
        window = NSWindow(contentRect: NSRect(x: -30000, y: -30000, width: stageWidth, height: height), styleMask: .borderless, backing: .buffered, defer: false)
        super.init()
        webView.navigationDelegate = self
        window.contentView = webView
        window.orderFrontRegardless()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded?.resume()
        loaded = nil
    }

    func load() async {
        await withCheckedContinuation { cont in
            loaded = cont
            let page = options.tour ? "out/tour/index.html" : "index.html"
            webView.load(URLRequest(url: URL(string: "quill-video://app/video/\(page)")!))
        }
    }

    func seek(_ t: Double) async throws {
        _ = try await webView.callAsyncJavaScript("await window.seek(t); return true", arguments: ["t": t], contentWorld: .page)
    }

    func snapshot(x: Int = 0, width: Int = width, height: Int = height, pixelWidth: Int? = nil) async throws -> CGImage {
        let config = WKSnapshotConfiguration()
        config.rect = NSRect(x: x, y: 0, width: width, height: height)
        config.afterScreenUpdates = true
        // snapshotWidth is in points; the image comes out at that times the backing scale.
        if let pixelWidth { config.snapshotWidth = NSNumber(value: Double(pixelWidth) / window.backingScaleFactor) }
        let image = try await webView.takeSnapshot(configuration: config)
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { throw URLError(.cannotDecodeContentData) }
        return cg
    }

    var plate: CGImage?
    var plateKey = ""
    var layer: CGImage?
    var freezeKey = 0
    var camera: [CGFloat] = []

    func capture(_ t: Double) async throws -> CGImage {
        guard options.tour else {
            try await seek(t)
            return try await snapshot()
        }
        guard let data = try await webView.callAsyncJavaScript("return await window.capture(t)", arguments: ["t": t], contentWorld: .page) as? [Any] else {
            throw StillError.staging("tour")
        }
        if data.isEmpty {
            camera = []
            return try await snapshot(pixelWidth: 1920)
        }
        camera = data.prefix(6).map { CGFloat(($0 as! NSNumber).doubleValue) }
        let key = data[6] as! String
        if key != plateKey || plate == nil {
            plate = try await snapshot(pixelWidth: 1920)
            plateKey = key
        }
        let current = (data[7] as! NSNumber).intValue
        if current == 0 || current != freezeKey || layer == nil {
            layer = try await snapshot(x: 1920, width: 1240, height: 1000, pixelWidth: 3100)
            freezeKey = current
        }
        return plate!
    }

    func composite(_ image: CGImage, in ctx: CGContext) {
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard !camera.isEmpty, let layer else { return }
        let x = camera[0], y = camera[1], z = camera[2]
        let left = camera[3], top = camera[4], radius = camera[5]
        let crop = CGRect(x: left, y: 0, width: 1920 - left + radius, height: 1080 - top)
        ctx.addPath(CGPath(roundedRect: crop, cornerWidth: radius, cornerHeight: radius, transform: nil))
        ctx.clip()
        ctx.draw(layer, in: CGRect(x: x - 100*z, y: 1080 - y - 900*z, width: 1240*z, height: 1000*z))
    }

    func draw(_ image: CGImage, into buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )!
        composite(image, in: ctx)
    }

    func writeStills() async throws {
        let dir = options.stillsDir ?? options.output.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for t in options.stills {
            let frame = try await capture(t)
            let image = camera.isEmpty ? frame : compositedStill(frame)
            let rep = NSBitmapImageRep(cgImage: image)
            let file = dir.appendingPathComponent(String(format: "t%05.2f.png", t))
            try rep.representation(using: .png, properties: [:])?.write(to: file)
            print("still \(file.lastPathComponent)")
        }
    }

    func compositedStill(_ frame: CGImage) -> CGImage {
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        composite(frame, in: ctx)
        return ctx.makeImage()!
    }

    func writeVideo() async throws {
        try? FileManager.default.removeItem(at: options.output)
        let writer = try AVAssetWriter(outputURL: options.output, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: options.bitrate,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: options.fps * 2,
            ],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let duration = try await webView.callAsyncJavaScript("return window.DURATION", contentWorld: .page) as? Double ?? 60
        let offset = options.firstFrame
        let total = Int(duration * Double(options.fps))
        let frames = options.frameCount ?? (total - offset)
        guard offset >= 0, offset < total, frames > 0, frames <= total - offset else {
            throw StillError.staging("frame range")
        }
        let started = Date()
        for frame in 0..<frames {
            let image = try await capture(Double(frame + offset) / Double(options.fps))
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
            guard let buffer else { throw URLError(.cannotCreateFile) }
            draw(image, into: buffer)
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(options.fps)))
            if frame % options.fps == 0 {
                print(String(format: "%5.1fs / %.0fs  (%.0fs elapsed)", Double(frame) / Double(options.fps), duration, Date().timeIntervalSince(started)))
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        if let error = writer.error { throw error }
        print("wrote \(options.output.path)")
    }

    func writeAudio(muxing video: URL) async throws {
        let raw = try await webView.callAsyncJavaScript("return window.audioCues()", contentWorld: .page) as? [[String: Any]] ?? []
        let cues = raw.compactMap { d -> Cue? in
            guard let t = d["t"] as? Double, let kind = d["kind"] as? String else { return nil }
            return Cue(t: t, kind: kind)
        }
        let duration = try await webView.callAsyncJavaScript("return window.DURATION", contentWorld: .page) as? Double ?? 60
        var mix = AudioMix(duration: duration)
        mix.addEffects(cues, gain: options.effectsGain)
        if let music = options.music { try mix.addMusic(from: music, gain: options.musicGain) }
        mix.normalize()
        let audio = options.output.deletingPathExtension().appendingPathExtension("m4a")
        try mix.write(to: audio)
        try await mux(video: video, audio: audio, into: options.output)
        print("wrote \(options.output.path) with \(cues.count) cues\(options.music.map { " and \($0.lastPathComponent)" } ?? "")")
    }

    // The story's photos as PNGs, written into the output directory for the seed script.
    func writePhotos() async throws {
        let dir = options.output
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let photos = try await webView.callAsyncJavaScript("return await window.exportPhotos()", contentWorld: .page) as? [[String: Any]] ?? []
        for photo in photos {
            guard let key = photo["key"] as? String, let url = photo["png"] as? String,
                  let comma = url.firstIndex(of: ","), let data = Data(base64Encoded: String(url[url.index(after: comma)...])) else {
                throw URLError(.cannotDecodeContentData)
            }
            let file = dir.appendingPathComponent("\(key).png")
            try data.write(to: file)
            print("photo \(file.lastPathComponent)")
        }
    }

    // Named stills from video/stills.js: the window alone, 2 pixels per point, transparent, as WebP.
    // The page is reloaded for each, since staging a still rearranges it.
    func writeStillSet() async throws {
        let dir = options.output
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let appearances: [(suffix: String, name: NSAppearance.Name)] = switch options.appearance {
        case "dark": [("-dark", .darkAqua)]
        case "both": [("", .aqua), ("-dark", .darkAqua)]
        default: [("", .aqua)]
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("quill-stills-\(ProcessInfo.processInfo.processIdentifier)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        for name in options.stillSet {
            for appearance in appearances {
                webView.appearance = NSAppearance(named: appearance.name)
                await load()
                let staged = try await webView.callAsyncJavaScript("return await window.stageStill(name)", arguments: ["name": name], contentWorld: .page) as? [String: Any]
                guard let w = (staged?["width"] as? NSNumber)?.intValue, let h = (staged?["height"] as? NSNumber)?.intValue,
                      let file = staged?["file"] as? String, w <= width, h <= height else {
                    throw StillError.staging(name)
                }
                let image = try await snapshot(width: w, height: h, pixelWidth: 2 * w)
                guard image.width == 2 * w, image.height == 2 * h else { throw StillError.size(name, image.width, image.height) }
                let png = tmp.appendingPathComponent("\(file)\(appearance.suffix).png")
                try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: png)
                let webp = dir.appendingPathComponent("\(file)\(appearance.suffix).webp")
                let cwebp = Process()
                cwebp.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                cwebp.arguments = ["cwebp", "-quiet", "-q", "90", "-alpha_q", "100", png.path, "-o", webp.path]
                try cwebp.run()
                cwebp.waitUntilExit()
                guard cwebp.terminationStatus == 0 else { throw StillError.encode(webp.lastPathComponent) }
                print("still \(webp.lastPathComponent)  \(image.width)×\(image.height)")
                // A 1-pixel-per-point twin for the site's srcset, snapshotted again at that size so WebKit
                // draws its text there. Shrinking the 2x image instead halves every stroke, which reads as
                // grey, uneven type on the 100% and 125% screens this twin is for.
                if (staged?["half"] as? Bool) == true {
                    let small = try await snapshot(width: w, height: h, pixelWidth: w)
                    guard small.width == w, small.height == h else { throw StillError.size(name, small.width, small.height) }
                    let smallPNG = tmp.appendingPathComponent("\(file)-1x\(appearance.suffix).png")
                    try NSBitmapImageRep(cgImage: small).representation(using: .png, properties: [:])?.write(to: smallPNG)
                    let half = dir.appendingPathComponent("\(file)-1x\(appearance.suffix).webp")
                    let encode = Process()
                    encode.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                    encode.arguments = ["cwebp", "-quiet", "-q", "90", "-alpha_q", "100", smallPNG.path, "-o", half.path]
                    try encode.run()
                    encode.waitUntilExit()
                    guard encode.terminationStatus == 0 else { throw StillError.encode(half.lastPathComponent) }
                    print("still \(half.lastPathComponent)  \(w)×\(h)")
                }
            }
        }
    }

    func run() async throws {
        await load()
        if !options.stillSet.isEmpty {
            try await writeStillSet()
        } else if options.exportPhotos {
            try await writePhotos()
        } else if let video = options.mux {
            try await writeAudio(muxing: video)
        } else if options.stills.isEmpty {
            try await writeVideo()
        } else {
            try await writeStills()
        }
    }
}

enum StillError: Error {
    case staging(String)
    case size(String, Int, Int)
    case encode(String)
}
