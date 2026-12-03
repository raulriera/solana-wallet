// Renders the App Store images in slides.json with WebKit: one device's slides, from
// .claude/screenshots/<device>/captures into .claude/screenshots/<device>/output, or the creatives, and
// the looping videos of those that move, into .claude/screenshots/creatives.

import AVFoundation
import AppKit
import WebKit

struct Device: Codable {
    let name: String
    let size: CGSize
}

struct Slide: Codable {
    let id: String
    let headline: String
    let subhead: String
    let captures: [String]
    let fade: Double?
}

struct Creative: Codable {
    let id: String
    let size: CGSize
    let headline: String
    let features: [String]
    let captures: [String]
    let video: Bool
}

struct Manifest: Decodable {
    let devices: [String: Device]
    let slides: [Slide]
    let icon: String
    let creatives: [Creative]
}

struct Capture: Encodable {
    let url: URL
    let size: CGSize
}

struct SlidePage: Encodable {
    let device: Device
    let slide: Slide
    let captures: [Capture]
}

struct CreativePage: Encodable {
    let creative: Creative
    let captures: [Capture]
    let icon: String
    let shapes: [String: String]
}

enum RenderError: Error, CustomStringConvertible {
    case usage
    case unknownDevice(String)
    case unreadable(String)
    case page(String)
    case snapshot(String)
    case video(String)

    var description: String {
        switch self {
        case .usage: "Usage: swift render.swift <device | creatives>"
        case .unknownDevice(let name): "slides.json has no device named \(name)."
        case .unreadable(let path): "Couldn't read \(path)."
        case .page(let name): "The page for \(name) didn't finish drawing. Check it in Web Inspector."
        case .snapshot(let name): "Couldn't save \(name) as a PNG."
        case .video(let name): "Couldn't write the video \(name)."
        }
    }
}

@MainActor final class Renderer: NSObject, WKNavigationDelegate {
    private let webView = WKWebView()
    private var loading: CheckedContinuation<Void, Error>?

    override init() {
        super.init()
        webView.navigationDelegate = self
    }

    func render(_ page: some Encodable, with template: URL, size: CGSize, to file: URL) async throws {
        try await show(page, with: template, size: size, for: file.lastPathComponent)
        let image = try await snapshot(of: file.lastPathComponent, size: size)
        guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw RenderError.snapshot(file.lastPathComponent)
        }
        try png.write(to: file)
        print("Rendered \(file.lastPathComponent)")
    }

    /// Records a looping video: each frame calls the page's `drift` with the loop's progress, from 0 up to 1.
    func record(_ page: some Encodable, with template: URL, size: CGSize, to file: URL) async throws {
        let rate = 30
        let frames = 10 * rate
        try await show(page, with: template, size: size, for: file.lastPathComponent)
        try? FileManager.default.removeItem(at: file)
        let writer = try AVAssetWriter(outputURL: file, fileType: .mov)
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: Int(size.width),
                AVVideoHeightKey: Int(size.height),
                AVVideoColorPropertiesKey: [
                    AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                    AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                    AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
                ],
                AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 40_000_000],
            ]
        )
        let receiver = writer.inputPixelBufferReceiver(
            for: input,
            pixelBufferAttributes: CVPixelBufferCreationAttributes(
                pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
                size: CVImageSize(width: Int(size.width), height: Int(size.height)),
                compatibility: [.cgBitmapContext, .cgImage]
            )
        )
        try writer.start()
        writer.startSession(atSourceTime: .zero)
        guard let pool = receiver.pixelBufferPool else { throw RenderError.video(file.lastPathComponent) }
        for frame in 0..<frames {
            _ = try await webView.evaluateJavaScript("drift(\(Double(frame) / Double(frames)))")
            let image = try await snapshot(of: file.lastPathComponent, size: size)
            var buffer = try pool.makeMutablePixelBuffer()
            try buffer.accessUnsafeMutableRawPlaneBytes { planes in
                guard let space = image.colorSpace,
                    let context = CGContext(
                        data: planes[0].bytes.baseAddress,
                        width: Int(size.width),
                        height: Int(size.height),
                        bitsPerComponent: 8,
                        bytesPerRow: planes[0].properties.bytesPerRow,
                        space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
                    )
                else { throw RenderError.video(file.lastPathComponent) }
                context.draw(image, in: CGRect(origin: .zero, size: size))
            }
            let time = CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(rate))
            try await receiver.append(CVReadOnlyPixelBuffer(buffer), with: time)
        }
        receiver.finish()
        await writer.finishWriting()
        guard writer.status == .completed else { throw RenderError.video(file.lastPathComponent) }
        print("Recorded \(file.lastPathComponent)")
    }

    private func show(_ page: some Encodable, with template: URL, size: CGSize, for name: String) async throws {
        webView.frame = CGRect(origin: .zero, size: size)
        let json = try JSONEncoder().encode(page)
        let script = WKUserScript(
            source: "window.page = \(String(decoding: json, as: UTF8.self));",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        webView.configuration.userContentController.removeAllUserScripts()
        webView.configuration.userContentController.addUserScript(script)
        try await load(template)
        let check = "window.rendered === true && Array.from(document.images).every(image => image.naturalWidth > 0)"
        guard try await webView.evaluateJavaScript(check) as? Bool == true else { throw RenderError.page(name) }
    }

    private func load(_ template: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            loading = continuation
            webView.loadFileURL(template, allowingReadAccessTo: URL(filePath: "/"))
        }
    }

    private func snapshot(of name: String, size: CGSize) async throws -> CGImage {
        let image = try await webView.takeSnapshot(configuration: nil)
        var rect = CGRect(origin: .zero, size: size)
        guard let source = image.cgImage(forProposedRect: &rect, context: nil, hints: nil),
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: Int(size.width),
                height: Int(size.height),
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        else { throw RenderError.snapshot(name) }
        context.draw(source, in: rect)
        guard let opaque = context.makeImage() else { throw RenderError.snapshot(name) }
        return opaque
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading?.resume()
        loading = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loading?.resume(throwing: error)
        loading = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loading?.resume(throwing: error)
        loading = nil
    }
}

func capture(at url: URL) throws -> Capture {
    guard let image = NSImageRep(contentsOf: url) else { throw RenderError.unreadable(url.path) }
    return Capture(url: url, size: CGSize(width: image.pixelsWide, height: image.pixelsHigh))
}

let skill = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let root = skill.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let screenshots = root.appending(path: ".claude/screenshots")

do {
    guard CommandLine.arguments.count == 2 else { throw RenderError.usage }
    let name = CommandLine.arguments[1]
    let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: skill.appending(path: "slides.json")))
    let renderer = Renderer()
    if name == "creatives" {
        let icon = root.appending(path: manifest.icon)
        let assets = try FileManager.default.contentsOfDirectory(
            at: icon.appending(path: "Assets"),
            includingPropertiesForKeys: nil
        ).filter { $0.pathExtension == "svg" }
        let shapes = try Dictionary(
            uniqueKeysWithValues: assets.map {
                ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8))
            }
        )
        let output = screenshots.appending(path: "creatives")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for creative in manifest.creatives {
            let page = CreativePage(
                creative: creative,
                captures: try creative.captures.map { try capture(at: screenshots.appending(path: $0)) },
                icon: try String(contentsOf: icon.appending(path: "icon.json"), encoding: .utf8),
                shapes: shapes
            )
            let template = skill.appending(path: "creative.html")
            let file = output.appending(path: creative.id)
            try await renderer.render(
                page,
                with: template,
                size: creative.size,
                to: file.appendingPathExtension("png")
            )
            if creative.video {
                try await renderer.record(
                    page,
                    with: template,
                    size: creative.size,
                    to: file.appendingPathExtension("mov")
                )
            }
        }
    } else {
        guard let device = manifest.devices[name] else { throw RenderError.unknownDevice(name) }
        let folder = screenshots.appending(path: name)
        let output = folder.appending(path: "output")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for slide in manifest.slides {
            let page = SlidePage(
                device: device,
                slide: slide,
                captures: try slide.captures.map { try capture(at: folder.appending(path: "captures/\($0).png")) }
            )
            try await renderer.render(
                page,
                with: skill.appending(path: "template.html"),
                size: device.size,
                to: output.appending(path: "\(slide.id).png")
            )
        }
    }
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
