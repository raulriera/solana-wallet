// Renders the App Store images in slides.json with WebKit: one device's slides, from
// .claude/screenshots/<device>/captures into .claude/screenshots/<device>/output, or the creatives into
// .claude/screenshots/creatives.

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
    case snapshot(String)

    var description: String {
        switch self {
        case .usage: "Usage: swift render.swift <device | creatives>"
        case .unknownDevice(let name): "slides.json has no device named \(name)."
        case .unreadable(let path): "Couldn't read \(path)."
        case .snapshot(let name): "Couldn't save \(name) as a PNG."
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
        try await snapshot(of: file.lastPathComponent, size: size).write(to: file)
        print("Rendered \(file.lastPathComponent)")
    }

    private func load(_ template: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            loading = continuation
            webView.loadFileURL(template, allowingReadAccessTo: URL(filePath: "/"))
        }
    }

    private func snapshot(of name: String, size: CGSize) async throws -> Data {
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
        guard let opaque = context.makeImage(),
            let png = NSBitmapImageRep(cgImage: opaque).representation(using: .png, properties: [:])
        else { throw RenderError.snapshot(name) }
        return png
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
        )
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
            try await renderer.render(
                page,
                with: skill.appending(path: "creative.html"),
                size: creative.size,
                to: output.appending(path: "\(creative.id).png")
            )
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
