// Renders the slides in slides.json for one device with WebKit, from .claude/screenshots/<device>/captures
// into .claude/screenshots/<device>/output.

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

struct Manifest: Decodable {
    let devices: [String: Device]
    let slides: [Slide]
}

struct Capture: Encodable {
    let url: URL
    let size: CGSize
}

struct Page: Encodable {
    let device: Device
    let slide: Slide
    let captures: [Capture]
}

enum RenderError: Error, CustomStringConvertible {
    case usage
    case unknownDevice(String)
    case unreadable(String)
    case snapshot(String)

    var description: String {
        switch self {
        case .usage: "Usage: swift render.swift <device>"
        case .unknownDevice(let name): "slides.json has no device named \(name)."
        case .unreadable(let path): "Couldn't read \(path)."
        case .snapshot(let id): "Couldn't save the slide \(id) as a PNG."
        }
    }
}

@MainActor final class Renderer: NSObject, WKNavigationDelegate {
    private let webView = WKWebView()
    private var loading: CheckedContinuation<Void, Error>?

    func render(_ name: String) async throws {
        let skill = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let folder = skill.deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "screenshots/\(name)")
        let slides = try Data(contentsOf: skill.appending(path: "slides.json"))
        let manifest = try JSONDecoder().decode(Manifest.self, from: slides)
        guard let device = manifest.devices[name] else { throw RenderError.unknownDevice(name) }
        let output = folder.appending(path: "output")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        webView.frame = CGRect(origin: .zero, size: device.size)
        webView.navigationDelegate = self

        for slide in manifest.slides {
            let captures = try slide.captures.map { capture in
                let url = folder.appending(path: "captures/\(capture).png")
                guard let image = NSImageRep(contentsOf: url) else { throw RenderError.unreadable(url.path) }
                return Capture(url: url, size: CGSize(width: image.pixelsWide, height: image.pixelsHigh))
            }
            let page = try JSONEncoder().encode(Page(device: device, slide: slide, captures: captures))
            let script = WKUserScript(
                source: "window.page = \(String(decoding: page, as: UTF8.self));",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
            webView.configuration.userContentController.removeAllUserScripts()
            webView.configuration.userContentController.addUserScript(script)
            try await load(skill.appending(path: "template.html"))
            try await snapshot(of: slide.id, size: device.size).write(to: output.appending(path: "\(slide.id).png"))
            print("Rendered \(slide.id)")
        }
    }

    private func load(_ template: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            loading = continuation
            webView.loadFileURL(template, allowingReadAccessTo: URL(filePath: "/"))
        }
    }

    private func snapshot(of id: String, size: CGSize) async throws -> Data {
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
        else { throw RenderError.snapshot(id) }
        context.draw(source, in: rect)
        guard let opaque = context.makeImage(),
            let png = NSBitmapImageRep(cgImage: opaque).representation(using: .png, properties: [:])
        else { throw RenderError.snapshot(id) }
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

do {
    guard CommandLine.arguments.count == 2 else { throw RenderError.usage }
    try await Renderer().render(CommandLine.arguments[1])
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
