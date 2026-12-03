// Renders the slides in slides.json for one device from its captures, with WebKit.
// Usage: swift render.swift <device> <folder>
// Reads <folder>/<device>/captures/<capture>.png and writes <folder>/<device>/output/<slide id>.png.

import AppKit
import WebKit

struct Manifest: Decodable {
    struct Device: Decodable {
        let name: String
        let size: [Double]
    }
    struct Slide: Decodable {
        let id: String
        let headline: String
        let subhead: String
        let layout: String
        let captures: [String]
        let fade: Double?
    }

    let devices: [String: Device]
    let slides: [Slide]
}

struct Payload: Encodable {
    struct Size: Encodable { let width: Double, height: Double }
    struct Capture: Encodable { let url: String, width: Double, height: Double }

    let size: Size
    let device: String
    let headline: String
    let subhead: String
    let layout: String
    let captures: [Capture]
    let fade: Double?
}

enum RenderError: Error, CustomStringConvertible {
    case usage
    case unknownDevice(String)
    case missingCapture(String)
    case unreadable(String)
    case timeout(String)
    case snapshot(String)

    var description: String {
        switch self {
        case .usage: "Usage: swift render.swift <device> <folder>"
        case .unknownDevice(let name): "slides.json has no device named \(name)."
        case .missingCapture(let path): "Missing capture: \(path)"
        case .unreadable(let path): "Couldn't read \(path)."
        case .timeout(let id): "The slide \(id) didn't finish loading."
        case .snapshot(let id): "Couldn't save the slide \(id) as a PNG."
        }
    }
}

@MainActor final class Renderer: NSObject, WKNavigationDelegate {
    private let webView = WKWebView()
    private var loading: CheckedContinuation<Void, Error>?

    func render() async throws {
        let arguments = CommandLine.arguments
        guard arguments.count == 3 else { throw RenderError.usage }
        let skill = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let folder = URL(fileURLWithPath: arguments[2]).appending(path: arguments[1])
        let slides = try Data(contentsOf: skill.appending(path: "slides.json"))
        let manifest = try JSONDecoder().decode(Manifest.self, from: slides)
        guard let device = manifest.devices[arguments[1]] else { throw RenderError.unknownDevice(arguments[1]) }
        let size = CGSize(width: device.size[0], height: device.size[1])
        let output = folder.appending(path: "output")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        webView.frame = CGRect(origin: .zero, size: size)
        webView.navigationDelegate = self

        for slide in manifest.slides {
            let captures = try slide.captures.map { name in
                let url = folder.appending(path: "captures/\(name).png")
                guard FileManager.default.fileExists(atPath: url.path) else {
                    throw RenderError.missingCapture(url.path)
                }
                guard let image = NSImageRep(contentsOf: url) else { throw RenderError.unreadable(url.path) }
                return Payload.Capture(
                    url: url.absoluteString,
                    width: Double(image.pixelsWide),
                    height: Double(image.pixelsHigh)
                )
            }
            let payload = Payload(
                size: .init(width: size.width, height: size.height),
                device: device.name,
                headline: slide.headline,
                subhead: slide.subhead,
                layout: slide.layout,
                captures: captures,
                fade: slide.fade
            )
            let json = String(decoding: try JSONEncoder().encode(payload), as: UTF8.self)
            let script = WKUserScript(
                source: "window.slide = \(json);",
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
            webView.configuration.userContentController.removeAllUserScripts()
            webView.configuration.userContentController.addUserScript(script)
            try await load(skill.appending(path: "template.html"))
            try await waitForImages(of: slide.id)
            try await snapshot(of: slide.id, size: size).write(to: output.appending(path: "\(slide.id).png"))
            print("Rendered \(slide.id)")
        }
    }

    private func load(_ template: URL) async throws {
        try await withCheckedThrowingContinuation { continuation in
            loading = continuation
            webView.loadFileURL(template, allowingReadAccessTo: URL(fileURLWithPath: "/"))
        }
    }

    private func waitForImages(of id: String) async throws {
        for _ in 0..<100 {
            let check = "Array.from(document.images).every(image => image.complete && image.naturalWidth > 0)"
            let ready = try await webView.evaluateJavaScript(check) as? Bool
            if ready == true { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw RenderError.timeout(id)
    }

    private func snapshot(of id: String, size: CGSize) async throws -> Data {
        let configuration = WKSnapshotConfiguration()
        configuration.rect = CGRect(origin: .zero, size: size)
        configuration.snapshotWidth = NSNumber(value: size.width)
        let image = try await webView.takeSnapshot(configuration: configuration)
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

let application = NSApplication.shared
MainActor.assumeIsolated {
    let renderer = Renderer()
    Task {
        do {
            try await renderer.render()
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }
}
application.run()
